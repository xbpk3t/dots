{
  config,
  globals,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.modules.AI.claude;
in
{
  options.modules.AI.claude = with lib; {
    enable = mkEnableOption "Enable Claude Code";
    permissionMode = mkOption {
      type = types.enum [
        "default"
        "yolo"
      ];
      default = "default";
      description = ''
        Permission model for Claude Code:
        - "default": Interactive mode with fine-grained allow/ask/deny rules (workstation)
        - "yolo":    Headless/daemon mode with bypassPermissions (container agent)
      '';
    };
  };

  config = lib.mkMerge [
    {
      programs.claude-code.enableMcpIntegration = true;
    }
    (lib.mkIf cfg.enable {
      modules.AI.mcp.enable = lib.mkDefault true;

      programs.agent-skills = {
        targets.claude = {
          enable = true;
          dest = ".claude/skills";
          structure = "link";
        };
      };
      programs = {
        claude-code = {
          enable = true;
          package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;

          rules.instr = ./instr.md;

          agents = {
            debugger = ./agents/debugger.md;
            python-pro = ./agents/python-pro.md;
            rust-engineer = ./agents/rust-engineer.md;
            frontend-developer = ./agents/frontend-developer.md;
            code-reviewer = ./agents/code-reviewer.md;
          };

          settings = {
            model = "${globals.models.dsf}[1m]";

            theme = "dark";
            outputStyle = "Concise";

            tui = "default";

            cleanupPeriodDays = 60;

            showClearContextOnPlanAccept = true;

            awaySummaryEnabled = false;

            autoMemoryEnabled = false;

            disableAutoMode = "disable";

            worktree = {
              bgIsolation = "none";
            };

            includeGitInstructions = false;

            # [2026-09-08] 不注册 claude-cli:// 深链 handler。
            # 不设的话 macOS 会在首次发 prompt 时把 URL Handler.app 重建到
            # ~/Applications/（约每 24h 一次，手动删不掉，见 anthropics/claude-code#41015）。
            disableDeepLinkRegistration = "disable";

            extraKnownMarketplaces = {
              ponytail = {
                source = {
                  source = "github";
                  repo = "DietrichGebert/ponytail";
                };
              };
            };

            enabledPlugins = {
              "ponytail@ponytail" = true;
            };

            env = {
              CLAUDE_CODE_SHELL = "${pkgs.bash}/bin/bash";

              CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
              DISABLE_ERROR_REPORTING = "1";
              DISABLE_TELEMETRY = "1";

              DISABLE_FEEDBACK_COMMAND = "1";
              CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY = "1";

              DISABLE_EXTRA_USAGE_COMMAND = "1";

              DISABLE_AUTOUPDATER = "1";
              CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL = "1";

              CLAUDE_AUTO_BACKGROUND_TASKS = "1";

              ENABLE_TOOL_SEARCH = "auto:5";

              CLAUDE_CODE_EFFORT_LEVEL = "max";

              ANTHROPIC_DEFAULT_FABLE_MODEL = "${globals.models.dsf}[1m]";
              ANTHROPIC_DEFAULT_OPUS_MODEL = "${globals.models.dsf}[1m]";
              ANTHROPIC_DEFAULT_SONNET_MODEL = "${globals.models.dsf}[1m]";
              ANTHROPIC_DEFAULT_HAIKU_MODEL = "${globals.models.dsf}[1m]";

              ANTHROPIC_CUSTOM_MODEL_OPTION = globals.models.glm;

              CLAUDE_CODE_ATTRIBUTION_HEADER = "0";

              CCX_WIKI_ROOT = "${config.home.homeDirectory}/Desktop/docs/wiki";
              CCX_AI_MODEL = globals.models.dsf;
              CCX_AI_BASE_URL = "${globals.llmGateway}/v1";
            };

            attribution = {
              commit = "";
              pr = "";
            };

          };
        };
      };

      home = {
        sessionVariables = {

          ANTHROPIC_BASE_URL = globals.llmGateway;
          ANTHROPIC_AUTH_TOKEN = "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";

          OPENAI_API_KEY = "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";
          LLM_GATEWAY = "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";
          OPENCODE_API_KEY = "$(cat ${config.sops.secrets.OPENCODE_API_KEY.path})";

          LLM_ANY_TOKEN = "$(cat ${config.sops.secrets.LLM_ANY_TOKEN.path})";
        };
        shellAliases = {
          cc = "claude";

        };

        file.".claude/keybindings.json" = {
          force = true;
          text = builtins.toJSON {
            "$schema" = "https://www.schemastore.org/claude-code-keybindings.json";
            "$docs" = "https://code.claude.com/docs/en/keybindings";
            bindings = [
              {
                context = "Chat";
                bindings."ctrl+q" = "command:compact";
              }
              {
                context = "ModelPicker";
                bindings = {
                  "h" = "modelPicker:decreaseEffort";
                  "l" = "modelPicker:increaseEffort";
                };
              }
              {
                context = "EffortSlider";
                bindings = {
                  "h" = "effortSlider:decreaseEffort";
                  "l" = "effortSlider:increaseEffort";
                };
              }
              {
                context = "Select";
                bindings = {
                  "g" = "select:first";
                  "shift+g" = "select:last";
                };
              }
            ];
          };
        };
      };

    })
    (lib.mkIf (cfg.enable && cfg.permissionMode == "default") {
      programs.claude-code.settings.permissions = {

        defaultMode = "acceptEdits";
        additionalDirectories = [
          "~/Desktop/dots"
          "~/Desktop/docs"
          "~/Desktop/docs-alfred"
          "~/Desktop/docs-images"
        ];
        allow = [
          "Bash(*)"
          "Read(*)"
          "Edit(*)"
          "Write(*)"

          "WebSearch(*)"
          "WebFetch(*)"
          "Skill(*)"
          "mcp__plugin_hm_chrome-devtools__*"
          "mcp__plugin_hm_github__*"
          "mcp__plugin_hm_linear__*"
          "mcp__plugin_hm_context7__*"
          "mcp__plugin_hm_deepwiki__*"
          "mcp__plugin_hm_magpie-web-search__*"
          "mcp__plugin_hm_deja__*"
        ];
        ask = [
          "Bash(git push *)"
          "Bash(git reset *)"
          "Bash(git clean *)"

          "Bash(rm *)"
          "Bash(sudo *)"
          "Bash(chmod *)"
          "Bash(chown *)"
          "Bash(dd *)"

          "Bash(npm publish *)"
          "Bash(pnpm publish *)"
          "Bash(cargo publish *)"

          "Bash(terraform apply *)"
          "Bash(terraform destroy *)"
          "Bash(tofu apply *)"
          "Bash(tofu destroy *)"

          "Bash(kubectl delete *)"
          "Bash(docker rm *)"
          "Bash(docker rmi *)"
          "Bash(docker system prune *)"
        ];
        deny = [ ];
      };
    })

    (lib.mkIf (cfg.enable && cfg.permissionMode == "yolo") {
      programs.claude-code.settings = {
        skipDangerousModePermissionPrompt = true;

        permissions = {
          defaultMode = "bypassPermissions";
          deny = [ ];
        };
      };
    })
  ];
}
