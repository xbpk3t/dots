{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.docker-auth;
in
{
  options.modules.os.docker-auth.enable = lib.mkEnableOption "DOCKER_HUB_TOKEN session env";

  config = lib.mkIf cfg.enable {
    home.sessionVariables.DOCKER_HUB_TOKEN = "$(cat ${config.sops.secrets.DOCKER_HUB_TOKEN.path})";
  };
}
