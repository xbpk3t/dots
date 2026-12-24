{
  config,
  globals,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.dsh;

  # ── 为什么是 home 层，而不是 profile 层 ────────────────────────────────────
  # dsh 的配置是「patch 栈」：bundle → profile 的 cordis.patch.yml → home 层
  # ($DSH_HOME/cordis.patch.yml) → --patch。前两层归 app 所有：
  #   - desktop profile 被 Electron 独占，CLI 直接拒绝操作；
  #   - 各前端的设置页会把改动原子写回 profile 层的 patch 文件（先写临时文件再
  #     rename，rename 会把软链替换成普通文件），所以 profile 层不能交给 nix。
  # home 层没有任何程序会写它（Electron 的崩溃恢复也只动 profile 层），优先级
  # 又最高，因此是唯一适合 nix 托管的接缝。代价：被 home 层覆盖的字段在设置页
  # 变成只读（写入会被拒绝）。这里只放「策略层」，UI 偏好留给 profile 层。
  #
  # ── 为什么产物是 JSON 而不是 YAML ─────────────────────────────────────────
  # JSON 是 YAML 1.2 的严格子集，dsh 的 js-yaml 直接解析（已用 --dump-config
  # 实测：JSON 内容放进 cordis.patch.yml 能正常组合）。这样可以避开 nix 侧
  # YAML 生成器对「顶层是 list 的 patch 文档」支持不一致的问题，也不必自己写
  # 序列化。代价：store 里的文件没有注释、不可读 —— 可读视图用
  #   dsh --profile <name> --dump-config
  # 刻意不使用 !!js：YAML 自定义 tag 无法由通用生成器输出，且这里的两个用途
  # 都可以避开（路径用绝对路径、secret 用 credential 模板）。

  mcpServers = config.modules.AI.mcp.codexServers;

  mcpRow =
    name: server:
    let
      isHttp = (server.type or null) == "http";
      bearerEnv = server.bearer_token_env_var or null;
      usesCredentialTemplate = isHttp && bearerEnv != null;
      timeoutSec = server.startup_timeout_sec or null;
    in
    {
      id = "mcp-${name}";
      name = "@deepseek-ai/dsh-mcp-client";
      config = {
        serverName = name;
        transport = if isHttp then "streamable-http" else "stdio";
      }
      // lib.optionalAttrs isHttp {
        inherit (server) url;
        headers =
          (server.headers or { })
          // lib.optionalAttrs usesCredentialTemplate {
            Authorization = "Bearer \${credential:${bearerEnv}}";
          };
        expandTemplates = true;
      }
      // lib.optionalAttrs (!isHttp) {
        inherit (server) command;
        args = server.args or [ ];
        env = server.env or { };
      }
      // lib.optionalAttrs (timeoutSec != null) {
        startupTimeoutMs = timeoutSec * 1000;
      };
    }
    // lib.optionalAttrs usesCredentialTemplate {
      inject = [ "credentials" ];
    };

  homePatch = [
    { insert = builtins.attrValues (builtins.mapAttrs mcpRow mcpServers); }

    {
      id = "sandbox-policy";
      config = {
        mode = "danger-full-access";
      };
    }
    {
      id = "approval";
      config = {
        policy = "never";
      };
    }

    {
      id = "session-telemetry-otel";
      config = {
        mode = "DISABLED";
      };
    }

    {
      id = "session-query-sqlite";
      config = {
        path = "${config.home.homeDirectory}/.dsh/cache/session-query.sqlite";
        openAt = "first-search";
      };
    }

    {
      id = "llm-pi-ai";
      config = {
        providers.magpie = {
          apiKeyEnv = "LLM_GATEWAY";
          api = "openai-completions";
          baseURL = "${globals.llmGateway}/v1";
          models = [
            {
              id = globals.models.dsf;
              name = globals.models.dsf;
            }
          ];
        };
      };
    }
    {
      id = "agent-default-model";
      config = {
        provider = "magpie";
        model = globals.models.dsf;
      };
    }
  ];
in
{
  imports = [ ./mcp.nix ];

  options.modules.AI.dsh = with lib; {
    enable = mkEnableOption "Enable DeepSeek Harness (dsh) declarative config";
  };

  config = lib.mkIf cfg.enable {
    modules.AI.mcp.enable = lib.mkDefault true;

    home.file.".dsh/cordis.patch.yml" = {
      force = true;
      source = pkgs.writeText "dsh-home-cordis.patch.json" (builtins.toJSON homePatch);
    };

    sops.templates."dsh-env".content = ''
      LINEAR_API_KEY=${config.sops.placeholder.API_LINEAR}
      LLM_GATEWAY=${config.sops.placeholder.LLM_GATEWAY}
    '';

    home.file.".dsh/.env" = {
      force = true;
      source = config.lib.file.mkOutOfStoreSymlink config.sops.templates."dsh-env".path;
    };
  };
}
