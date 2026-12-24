{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = lib.mkIf config.modules.desktop.gnome.enable {
    xdg.portal = {
      enable = true;

      extraPortals = [ pkgs.xdg-desktop-portal-gnome ];

      config.common.default = [
        "gnome"
        "gtk"
      ];
    };
  };
}
