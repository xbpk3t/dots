{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.infra.cloud-platform;
in
{
  config = lib.mkIf cfg.enable {

    home.sessionVariables = {
      CLOUDFLARE_ACCOUNT_ID = "$(cat ${config.sops.secrets.CF_ACCOUNT.path})";
      CLOUDFLARE_ZONE_ID = "$(cat ${config.sops.secrets.CF_ZONE.path})";
      CLOUDFLARE_API_TOKEN = "$(cat ${config.sops.secrets.CLOUDFLARE_API_TOKEN.path})";

      R2_ACCESS_KEY_ID = "$(cat ${config.sops.secrets.CF_R2_AK.path})";
      R2_SECRET_ACCESS_KEY = "$(cat ${config.sops.secrets.CF_R2_SK.path})";
      R2_ENDPOINT_URL = "https://$(cat ${config.sops.secrets.CF_ACCOUNT.path}).r2.cloudflarestorage.com";

      CF_SEND_TELEMETRY = "false";

      TAILSCALE_API_KEY = "$(cat ${config.sops.secrets.TAILSCALE_API_KEY.path})";
      TS_OAUTH_CLIENT_ID = "$(cat ${config.sops.secrets.TS_OAUTH_CLIENT_ID.path})";
      TS_OAUTH_SECRET = "$(cat ${config.sops.secrets.TS_OAUTH_SECRET.path})";
    };
  };
}
