{
  config,
  globals,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.codex;
  ccxEnv = import ../../../lib/meta/facts/ccx-env.nix {
    inherit globals;
    homeDirectory = config.home.homeDirectory;
  };
  codexDefaultModel = globals.models.gpt;
in
{
  imports = [ ./mcp.nix ];

  options.modules.AI.codex = with lib; {
    enable = mkEnableOption "Enable Codex";
  };

  config = lib.mkIf cfg.enable {
    modules.AI.mcp.enable = lib.mkDefault true;

    programs.codex = {
      enable = true;
      # [2026-04-18] 关闭 HM bridge 到 programs.mcp.servers 的自动整合：
      # mcp-servers-nix 在 HM bridge 下会裁剪 server 字段，仅保留 command/args/env/url/headers。
      # codex 专有字段（如 tools.*.approval_mode、startup_timeout_sec）需要直接放在 mcp_servers 里。
      enableMcpIntegration = false;
      package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex;

      settings = {
        model = codexDefaultModel;
        model_reasoning_effort = "xhigh";
        plan_mode_reasoning_effort = "xhigh";

        approval_policy = "on-request";
        sandbox_mode = "danger-full-access";
        file_opener = "cursor";
        network_access = true;
        exclude_tmpdir_env_var = false;
        exclude_slash_tmp = false;
        tui = {
          auto_mount_repo = true;
        };
        features = {
          streamable_shell = true;

          rmcp_client = true;
          unified_exec = true;
          view_image_tool = true;

          fast_mode = true;

          goals = true;

          hooks = true;
        };
        projects = {
          "${config.home.homeDirectory}/Desktop/dots" = {
            trust_level = "trusted";
          };
          "${config.home.homeDirectory}/Desktop/docs" = {
            trust_level = "trusted";
          };
          "${config.home.homeDirectory}/Desktop/docs-alfred" = {
            trust_level = "trusted";
          };
        };

        mcp_servers = config.modules.AI.mcp.codexServers;

        model_provider = "magpie";
        model_providers = {
          magpie = {
            name = "magpie";
            base_url = "${globals.llmGateway}/v1";
            env_key = "LLM_GATEWAY";
            wire_api = "responses";
          };
        };

      };

      profiles = {
        magpie = {
          model_provider = "magpie";
          model = codexDefaultModel;
        };
      };
    };

    home = {
      sessionVariables = {
        # https://github.com/openai/codex/issues/848
        # 允许 no-sandbox 模式运行。仅建议在可信本机环境使用。
        CODEX_UNSAFE_ALLOW_NO_SANDBOX = 1;

        OPENAI_API_KEY = "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";
        OPENAI_BASE_URL = "${globals.llmGateway}/v1";
        OPENAI_MODEL = "";

        LLM_GATEWAY = "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";
      }
      // ccxEnv;
      shellAliases = {
      };
    };

    home.file.".codex/config.toml".force = true;

    programs.agent-skills = {
      targets.codex = {
        enable = true;
        dest = ".codex/skills";
        structure = "link";
      };
    };
  };
}
