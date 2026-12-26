{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.infra.cloud-platform.tailscale-token;
in
{
  options.modules.infra.cloud-platform.tailscale-token.enable =
    lib.mkEnableOption "TAILSCALE_API_KEY session env (infra Terraform provider)";

  config = lib.mkIf cfg.enable {
    home.sessionVariables = {
      TAILSCALE_API_KEY = "$(cat ${config.sops.secrets.TAILSCALE_API_KEY.path})";
      TS_OAUTH_CLIENT_ID = "$(cat ${config.sops.secrets.TS_OAUTH_CLIENT_ID.path})";
      TS_OAUTH_SECRET = "$(cat ${config.sops.secrets.TS_OAUTH_SECRET.path})";
    };
  };
}
