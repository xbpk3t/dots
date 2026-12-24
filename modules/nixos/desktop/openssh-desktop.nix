{
  lib,
  config,
  ...
}:
let
  cfg = config.modules.desktop.openssh-desktop;
in
{
  options.modules.desktop.openssh-desktop.enable =
    lib.mkEnableOption "desktop SSH settings (X11 forwarding)";

  config.services.openssh.settings = lib.mkIf cfg.enable {
    X11Forwarding = true;
  };
}
