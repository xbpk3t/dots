{
  config,
  globals,
  lib,
  ...
}:
let
  cfg = config.modules.AI.opencode;
  webCfg = cfg.web;
in
{
  imports = [ ./mcp.nix ];

  options.modules.AI.opencode = with lib; {
    enable = mkEnableOption "OpenCode";

    web = {
      enable = mkEnableOption "OpenCode web service";

      bindAddress = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address the OpenCode web server binds to.";
      };

      port = mkOption {
        type = types.port;
        default = 4096;
        description = "Port the OpenCode web server listens on.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      modules.AI.mcp.enable = lib.mkDefault true;

      programs.opencode = {
        enable = true;

        enableMcpIntegration = true;

        settings = {
          model = "magpie/${globals.models.dsf}";

          provider.magpie = {
            npm = "@ai-sdk/openai-compatible";
            name = "Magpie";
            options = {
              baseURL = "${globals.llmGateway}/v1";
              apiKey = "{env:LLM_GATEWAY}";
            };
            models.${globals.models.dsf}.name = globals.models.dsf;
          };
        };
      };
    })

    (lib.mkIf (cfg.enable && webCfg.enable) {
      programs.opencode.web = {
        enable = true;
        extraArgs = [
          "--hostname"
          webCfg.bindAddress
          "--port"
          (toString webCfg.port)
        ];
        environmentFile = config.sops.templates."opencode-env".path;
      };

      sops.templates."opencode-env".content = ''
        OPENCODE_SERVER_PASSWORD=${config.sops.placeholder.ME_SK}
        LLM_GATEWAY=${config.sops.placeholder.LLM_GATEWAY}
      '';
    })
  ];
}
