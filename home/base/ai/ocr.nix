{
  config,
  globals,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.ocr;
in
{
  options.modules.AI.ocr = with lib; {
    enable = mkEnableOption "OpenCodeReview (ocr) AI code review CLI";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.open-code-review
    ];

    home.file.".opencodereview/config.json" = {
      force = true;
      source = (pkgs.formats.json { }).generate "ocr-config.json" {
        provider = "magpie";

        custom_providers.magpie = {
          url = globals.llmGateway;
          protocol = "anthropic";
          model = globals.models.dsf;

          api_key_cmd = "cat \"${config.sops.secrets.LLM_GATEWAY.path}\"";

          timeout_sec = 600;
        };

        max_tokens = 400000;

        effort = "high";

        language = "中文";

        telemetry.enabled = false;

      };
    };
  };
}
