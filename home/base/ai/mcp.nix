{
  config,
  globals,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.mcp;

  mcpSpecs = import ../../../lib/meta/facts/mcp-servers.nix;

  dejaVu = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.deja-vu;

  # hosted = 有 url 的 HTTP 端点；stdio = 本地 stdio 进程。两个谓词正交，
  # 从 mcpSpecs 分别推导（不要用其中一个当另一个的过滤源）。
  hostedServers = lib.filterAttrs (_: spec: spec ? url) mcpSpecs;
  stdioServers = lib.mapAttrs (_: spec: spec.stdio) (
    lib.filterAttrs (_: spec: spec ? stdio) mcpSpecs
  );
  serverUrl = name: mcpSpecs.${name}.url or "${globals.llmGateway}${mcpSpecs.${name}.path}";
  mkHttpServer = name: {
    type = "http";
    url = serverUrl name;
    bearer_token_env_var = mcpSpecs.${name}.tokenEnv;
    default_tools_approval_mode = "approve";
  };
  isHttp = name: builtins.elem name cfg.httpServers;

  declaresMcp = [
    "claude"
    "codex"
    "dsh"
    "opencode"
    "pi"
  ];
  noMcp = [
    "apm"
    "archon"
    "dagu"
    "deja"
    "dimcode"
    # 由 lib/meta/facts/pkgs.nix 生成的分组父开关，不是 agent。
    "enable"
    "mcp"
    "ocr"
    "opencli"
    "skills"
  ];
  unclassifiedAiModules = lib.subtractLists (declaresMcp ++ noMcp);
in
{
  imports = [
    inputs.mcp-servers-nix.homeManagerModules.default
  ];

  options.modules.AI.mcp = with lib; {
    enable = mkEnableOption "MCP server wiring (client-agnostic)" // {
      description = ''
        是否启用共享的 MCP server 配置。由 agent 模块自己 mkDefault 打开：
        启用任一 MCP 消费方（claude / codex / dsh / opencode）就为 true，
        新增 agent 时它自己声明，不用回头改这里的谓词。
      '';
    };

    isDesktop = mkEnableOption "desktop-only MCP servers (browser/GUI)" // {
      default = pkgs.stdenv.hostPlatform.isDarwin;
    };

    httpServers = mkOption {
      type = types.listOf (types.enum (builtins.attrNames hostedServers));
      default = [ ];
      description = ''
        Opt in to the hosted HTTP MCP endpoints for these servers instead of
        spawning local stdio processes. Default keeps the existing stdio path,
        so each host can choose independently (e.g. a 4G VPS opts in, while
        desktops keep stdio).

        Codex and dsh receive bearer_token_env_var; Claude Code receives
        per-server header overrides. Other clients may need their own auth wiring.
      '';
    };

    codexServers = mkOption {
      type = types.attrs;
      readOnly = true;
      internal = true;
      description = "mcp-servers-nix codex-flavor server view shared by Codex and dsh.";
    };

    piServers = mkOption {
      type = types.attrs;
      readOnly = true;
      internal = true;
      description = "Pi-native mcp.json mcpServers view derived from the shared MCP servers.";
    };
  };

  config = lib.mkMerge [
    {
      assertions =
        let
          undeclared = unclassifiedAiModules (builtins.attrNames config.modules.AI);
          undeclaredList = lib.concatStringsSep ", " undeclared;
        in
        lib.optional (undeclared != [ ]) {
          assertion = false;
          message =
            "modules.AI.mcp: 未分类的 AI 模块：${undeclaredList}\n"
            + "新增 agent 时，把它加进 mcp.nix 的 declaresMcp（消费共享 MCP）或 noMcp（不消费）。";
        };
    }

    (lib.mkIf cfg.enable {

      modules.AI.mcp.codexServers =
        (inputs.mcp-servers-nix.lib.evalModule pkgs {
          inherit (config.mcp-servers) programs settings;
          flavor = "codex";
        }).config.settings.servers;

      modules.AI.mcp.piServers =
        let
          servers =
            (inputs.mcp-servers-nix.lib.evalModule pkgs {
              inherit (config.mcp-servers) programs settings;
              flavor = "claude-code";
            }).config.settings.servers;
        in
        lib.filterAttrs (_: server: server != { }) (
          lib.mapAttrs (
            name: server:
            if server ? url then
              {
                inherit (server) url;
              }
              // lib.optionalAttrs (builtins.hasAttr name mcpSpecs && mcpSpecs.${name} ? claudeHeaders) {
                headers = mcpSpecs.${name}.claudeHeaders;
              }
            else
              lib.filterAttrs (
                key: _:
                lib.elem key [
                  "command"
                  "args"
                  "env"
                ]
              ) server
          ) servers
        );

      programs = {
        mcp.enable = true;

        claude-code.mcpServers =
          lib.genAttrs
            (
              [
                "linear"
                "magpie-web-search"
              ]
              ++ lib.filter isHttp (builtins.attrNames hostedServers)
            )
            (
              name:
              lib.mkIf config.modules.AI.claude.enable {
                type = "http";
                url = serverUrl name;
                headers = mcpSpecs.${name}.claudeHeaders;
              }
            );
      };

      mcp-servers = {
        programs = lib.mapAttrs (
          name: spec:
          lib.mkIf (!isHttp name) {
            enable = true;
            passwordCommand.${spec.env} = [
              "cat"
              config.sops.secrets.${spec.secret}.path
            ];
          }
        ) stdioServers;

        settings.servers = {

          "chrome-devtools" = lib.mkIf cfg.isDesktop {
            command = "${pkgs.chrome-devtools-mcp}/bin/chrome-devtools-mcp";
            args = [ ];
            default_tools_approval_mode = "approve";
          };

          github = lib.mkIf (isHttp "github") (mkHttpServer "github");

          context7 = lib.optionalAttrs (isHttp "context7") (mkHttpServer "context7") // {
            default_tools_approval_mode = "approve";
          };

          "magpie-web-search" = mkHttpServer "magpie-web-search";

          "linear" = mkHttpServer "linear";

          deepwiki = {
            type = "http";
            url = "https://mcp.deepwiki.com/mcp";
            startup_timeout_sec = 100;
            default_tools_approval_mode = "approve";
          };

          deja = {
            command = "${dejaVu}/bin/deja";
            args = [ "mcp" ];
            type = "stdio";
            default_tools_approval_mode = "approve";
          };

        };
      };

      home.sessionVariables = {
        LINEAR_API_KEY = "$(cat ${config.sops.secrets.API_LINEAR.path})";
        CONTEXT7_API_KEY = "$(cat ${config.sops.secrets.API_CONTEXT7.path})";
        TAVILY_API_KEY = "$(cat ${config.sops.secrets.API_TAVILY.path})";
        EXA_API_KEY = "$(cat ${config.sops.secrets.API_EXA.path})";
        KEENABLE_API_KEY = "$(cat ${config.sops.secrets.API_KEENABLE.path})";
      };
    })
  ];
}
