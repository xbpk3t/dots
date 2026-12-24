{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.infra.tailscale-token;
in
{
  options.modules.infra.tailscale-token.enable =
    lib.mkEnableOption "TAILSCALE_API_KEY session env (infra Terraform provider)";

  config = lib.mkIf cfg.enable {
    home.sessionVariables.TAILSCALE_API_KEY = "$(cat ${config.sops.secrets.TAILSCALE_API_KEY.path})";
  };
}
