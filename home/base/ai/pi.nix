{
  config,
  globals,
  lib,
  ...
}:
let
  cfg = config.modules.AI.pi;
  modelIds = lib.attrValues globals.models;
in
{
  imports = [ ./mcp.nix ];

  options.modules.AI.pi = with lib; {
    enable = mkEnableOption "Pi agent config shared with Archon provider-pi";
  };

  config = lib.mkIf cfg.enable {
    modules.AI.mcp.enable = lib.mkDefault true;

    home = {
      # provider-pi 内嵌 Pi SDK，读 ~/.pi/agent/*.json；模型与 MCP 配置都走这里。
      sessionVariables.LLM_GATEWAY = lib.mkDefault "$(cat ${config.sops.secrets.LLM_GATEWAY.path})";

      file = {
        ".pi/agent/models.json" = {
          force = true;
          text = builtins.toJSON {
            "$schema" = "https://pi.dev/schemas/models.schema.json";
            providers.magpie = {
              name = "magpie";
              baseUrl = "${globals.llmGateway}/v1";
              api = "openai-responses";
              apiKey = "$LLM_GATEWAY";
              models = map (id: { inherit id; }) modelIds;
            };
          };
        };

        ".pi/agent/settings.json" = {
          force = true;
          text = builtins.toJSON {
            defaultProvider = "magpie";
            defaultModel = globals.models.dsf;
            theme = "dark";
          };
        };

        ".pi/agent/mcp.json" = {
          force = true;
          text = builtins.toJSON {
            "$schema" = "https://pi.dev/schemas/mcp.schema.json";
            mcpServers = if config.modules.AI.mcp.enable then config.modules.AI.mcp.piServers else { };
          };
        };
      };
    };
  };
}
