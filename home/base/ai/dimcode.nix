{
  config,
  globals,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.dimcode;

  nativeCli = "${pkgs.dimcode}/libexec/dimcode/bin/dimcode";
  webAssets = "${pkgs.dimcode}/share/dimcode/web";
  modelConfigPath = "${config.home.homeDirectory}/.config/dim/model.json";

  dima = pkgs.writeShellApplication {
    name = "dima";
    text = ''
      export DIMCODE_WEB_ASSETS="${webAssets}"

      # dim 会把自身复制到 <home>/rust/dimcode-server 当 daemon，并支持
      # `dima update` 自替换安装目录；nix store 只读，直接关掉。
      export DIMCODE_DISABLE_AUTOUPDATER=1

      args=()
      ${lib.optionalString (cfg.mode == "model-config") ''
        args+=(--model-config "${modelConfigPath}")
      ''}
      exec "${nativeCli}" "''${args[@]}" "$@"
    '';
  };

  # dim 的 skills 只能来自 plugin（用户级 skills 目录完全不扫描）。plugin 的
  # 最小形态就是一个目录：dim-plugin.json 里写 `"skills": "skills"`，skills/
  # 下按 <id>/SKILL.md 放。直接把仓库里 agent-skills 共用的那份打包成 plugin。
  skillsPlugin = pkgs.runCommand "dim-skills-plugin" { } ''
    mkdir -p $out/skills
    cp -r ${./skills}/. $out/skills/
    cat > $out/dim-plugin.json <<'JSON'
    {
      "name": "dots-skills",
      "description": "Skills managed by the dots repo (shared with claude/codex via agent-skills)",
      "skills": "skills"
    }
    JSON
  '';

  mcpImportFile = pkgs.writeText "dim-mcp.json" (builtins.toJSON { inherit (cfg) mcpServers; });
in
{
  options.modules.AI.dimcode = with lib; {
    enable = mkEnableOption "Dim (dimcode alpha) coding agent";

    mode = mkOption {
      type = types.enum [
        "model-config"
        "provider"
      ];
      default = "model-config";
      description = ''
        - "model-config": 走 `~/.config/dim/model.json` + LLM gateway（本仓库
          的默认形态，模型/网关跟着 globals 走）
        - "provider": 不注入 --model-config，用 dim 自己的 `dima login`/account
          登录态和 provider 目录
      '';
    };

    contextWindow = mkOption {
      type = types.ints.positive;
      default = 1000000;
      description = "model.json 里声明的 contextWindow（模型真实容量）。";
    };

    maxOutputTokens = mkOption {
      type = types.ints.positive;
      default = 32768;
      description = "model.json 里的 maxOutputTokens / config.maxTokens。";
    };

    reasoningEffort = mkOption {
      type = types.nullOr types.str;
      default = "max";
      description = ''
        model.json 的 config.reasoning.effort（与 claude.nix 的
        CLAUDE_CODE_EFFORT_LEVEL 对齐）。null 表示不写这个字段。
        不能用 DIM_EFFORT_LEVEL 顶替：model-config 模式下它会被拒绝（实测）。
      '';
    };

    mcpServers = mkOption {
      type = types.attrsOf types.attrs;
      default = {
        context7 = {
          type = "http";
          url = "https://mcp.context7.com/mcp";
          headers.CONTEXT7_API_KEY = "\${CONTEXT7_API_KEY}";
        };
        "magpie-web-search" = {
          type = "http";
          url = "${globals.llmGateway}/mcp/magpie/web-search";
          headers.Authorization = "Bearer \${LLM_GATEWAY}";
        };
        linear = {
          type = "http";
          url = "https://mcp.linear.app/mcp";
          headers.Authorization = "Bearer \${LINEAR_API_KEY}";
        };
      };
      description = ''
        dim 的 MCP 条目（标准 mcpServers 文档）。这里是声明式来源，实际落地由
        activation 跑 `dima mcp import --yes` + `mcp enable`（幂等），因为 dim
        的持久配置在 SQLite 里，没有可写的配置文件。

        - http 条目：`${VAR}` 在请求时展开，secret 继续由 sops →
          sessionVariables 提供，不进 store。
        - stdio 条目：一并导入，但 dim 没有 mcp-servers-nix 的
          passwordCommand 等价物，需要 command 自己拿到凭据。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home = {
      packages = [ dima ];

      shellAliases.dimcode = "dima";
    };

    home.file.".config/dim/model.json" = lib.mkIf (cfg.mode == "model-config") {
      force = true;
      text = builtins.toJSON {
        defaultModel = {
          providerId = "magpie";
          modelId = globals.models.dsf;
        };
        providers = [
          {
            id = "magpie";
            kind = "openai-chat";
            apiKeyEnv = "LLM_GATEWAY";
            baseUrl = "${globals.llmGateway}/v1";
            models =
              map
                (id: {
                  inherit id;
                  inherit (cfg) contextWindow maxOutputTokens;
                  config = {
                    maxTokens = cfg.maxOutputTokens;
                  }
                  // lib.optionalAttrs (cfg.reasoningEffort != null) {
                    reasoning.effort = cfg.reasoningEffort;
                  };
                })
                [
                  globals.models.dsf
                  globals.models.glm
                ];
          }
        ];
      };
    };

    home.activation.dimcode = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      _dim=${dima}/bin/dima

      if [ -x "$_dim" ]; then
        ${lib.optionalString (cfg.mcpServers != { }) ''
          if ! _err=$("$_dim" mcp import ${mcpImportFile} --yes 2>&1); then
            echo "dimcode: mcp import 未执行（daemon 可能在跑旧配置）：$_err" >&2
          else
            for _id in ${lib.escapeShellArgs (builtins.attrNames cfg.mcpServers)}; do
              "$_dim" mcp enable "$_id" >/dev/null 2>&1 || true
            done
          fi
        ''}

        if ! "$_dim" plugin list 2>/dev/null | grep -q '^dots-skills '; then
          if ! _err=$("$_dim" plugin install ${skillsPlugin} 2>&1); then
            echo "dimcode: plugin install 未执行：$_err" >&2
          fi
        fi
      fi
    '';

  };
}
