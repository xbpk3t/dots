{
  config,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.infra.cloud-platform.rclone;
  infraFacts = import (mylib.relativeToRoot "infra/facts.nix");
  rcloneConfPath = config.sops.templates."rclone.conf".path;
in
{
  config = lib.mkIf cfg.enable {

    home = {
      file.".config/rclone/rclone.conf" = {
        force = true;
        source = config.lib.file.mkOutOfStoreSymlink rcloneConfPath;
      };
    };

    sops.templates."rclone.conf" = {
      content = ''
        [r2]
        type = s3
        provider = Cloudflare
        env_auth = false
        access_key_id = ${config.sops.placeholder.CF_R2_AK}
        secret_access_key = ${config.sops.placeholder.CF_R2_SK}
        region = auto
        endpoint = ${infraFacts.cloudflare.r2_endpoint}
        acl = private
      '';
    };
  };
}
