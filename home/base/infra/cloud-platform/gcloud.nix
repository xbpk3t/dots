{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.infra.cloud-platform.gcloud;

  gcloud = pkgs.google-cloud-sdk.withExtraComponents (
    map (name: pkgs.google-cloud-sdk.components.${name}) cfg.components
  );
in
{
  options.modules.infra.cloud-platform.gcloud = {
    enable = lib.mkEnableOption "Google Cloud SDK (gcloud / gsutil)";

    components = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Extra google-cloud-sdk components to install, by name.

        Empty by default: single-account, non-GKE usage only needs the base
        SDK (which already bundles alpha/beta/core/gsutil). Add
        "gke-gcloud-auth-plugin" if kubectl ever needs to reach GKE.
      '';
      example = [ "gke-gcloud-auth-plugin" ];
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ gcloud ];
  };
}
