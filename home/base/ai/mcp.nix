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

  dejaVu = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.deja-vu;

  hostedServers = {
    github = {
      url = "https://api.githubcopilot.com/mcp/";
      tokenEnv = "GITHUB_TOKEN";
      claudeHeaders.Authorization = "Bearer \${GITHUB_TOKEN}";
    };
    context7 = {
      url = "https://mcp.context7.com/mcp";
      tokenEnv = "CONTEXT7_API_KEY";
      claudeHeaders.CONTEXT7_API_KEY = "\${CONTEXT7_API_KEY}";
    };
  };
  stdioServers = {
    github = {
      env = "GITHUB_PERSONAL_ACCESS_TOKEN";
      secret = "GITHUB_TOKEN";
    };
    context7 = {
      env = "CONTEXT7_API_KEY";
      secret = "API_CONTEXT7";
    };
  };
  magpieSearchUrl = "${globals.llmGateway}/mcp/magpie/web-search";
  isHttp = name: builtins.elem name cfg.httpServers;

  declaresMcp = [
    "claude"
    "codex"
    "dsh"
    "opencode"
  ];
  noMcp = [
    "apm"
    "dagu"
    "deja"
    "dimcode"
    "mcp"
    "ocr"
    "opencli"
    "skills"
  ];
  unclassifiedAiModules = lib.subtractLists (declaresMcp ++ noMcp);
in
assert lib.assertMsg (
  builtins.attrNames hostedServers == builtins.attrNames stdioServers
) "modules.AI.mcp: hostedServers and stdioServers must expose the same server names";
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

      programs = {
        mcp.enable = true;

        claude-code.mcpServers = {
          linear = lib.mkIf config.modules.AI.claude.enable {
            type = "http";
            url = "https://mcp.linear.app/mcp";
            headers.Authorization = "Bearer \${LINEAR_API_KEY}";
          };
          "magpie-web-search" = lib.mkIf config.modules.AI.claude.enable {
            type = "http";
            url = magpieSearchUrl;
            headers.Authorization = "Bearer \${LLM_GATEWAY}";
          };
        }
        // lib.mapAttrs' (
          name: server:
          lib.nameValuePair name (
            lib.mkIf (config.modules.AI.claude.enable && isHttp name) {
              type = "http";
              inherit (server) url;
              headers = server.claudeHeaders;
            }
          )
        ) (lib.filterAttrs (_: server: server ? claudeHeaders) hostedServers);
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

          github = lib.mkIf (isHttp "github") {
            type = "http";
            inherit (hostedServers.github) url;
            bearer_token_env_var = hostedServers.github.tokenEnv;
            default_tools_approval_mode = "approve";
          };

          context7 = {
            default_tools_approval_mode = "approve";
          }
          // lib.optionalAttrs (isHttp "context7") {
            type = "http";
            inherit (hostedServers.context7) url;
            bearer_token_env_var = hostedServers.context7.tokenEnv;
          };

          "magpie-web-search" = {
            type = "http";
            url = magpieSearchUrl;
            bearer_token_env_var = "LLM_GATEWAY";
            default_tools_approval_mode = "approve";
          };

          "linear" = {
            type = "http";
            url = "https://mcp.linear.app/mcp";
            default_tools_approval_mode = "approve";
          }
          // lib.optionalAttrs (config.modules.AI.codex.enable or false) {
            bearer_token_env_var = "LINEAR_API_KEY";
          };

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
