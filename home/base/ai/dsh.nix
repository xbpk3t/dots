{
  config,
  globals,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.dsh;

  mcpServers = config.modules.AI.mcp.codexServers;

  mcpRow =
    name: server:
    let
      isHttp = (server.type or null) == "http";
      bearerEnv = server.bearer_token_env_var or (if name == "linear" then "LINEAR_API_KEY" else null);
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
          // lib.optionalAttrs (bearerEnv != null) {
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
    // lib.optionalAttrs (isHttp && bearerEnv != null) {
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
