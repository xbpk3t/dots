{
  lib,
  config,
  pkgs,
  ...
}:
with lib;
let
  cfg = config.modules.desktop.gnome;
in
{
  options.modules.desktop.gnome = {
    enable = mkEnableOption "GNOME desktop";
  };

  config = mkIf cfg.enable {
    systemd.defaultUnit = "graphical.target";

    services = {
      xserver = {
        enable = true;
      };

      displayManager.gdm = {
        enable = true;
      };

      desktopManager = {
        gnome.enable = true;
      };

      gnome = {
        gnome-keyring.enable = true;
        gcr-ssh-agent.enable = true;
      };

      greetd.enable = false;

      gvfs.enable = true;
      udisks2.enable = true;
      tumbler.enable = true;

      blueman.enable = true;
    };

    programs.dconf.enable = true;

    environment.systemPackages = with pkgs; [
      gnomeExtensions.appindicator
      gnomeExtensions.clipboard-indicator
      gnomeExtensions.dash-to-dock
      gnomeExtensions.tiling-assistant
      gnomeExtensions.caffeine
      gnomeExtensions.user-themes
      gnomeExtensions.vitals
      gnomeExtensions.blur-my-shell
      gnomeExtensions.vicinae
      gnomeExtensions.gsconnect
    ];

    networking.firewall = {
      allowedTCPPortRanges = [
        {
          from = 1714;
          to = 1764;
        }
      ];
      allowedUDPPortRanges = [
        {
          from = 1714;
          to = 1764;
        }
      ];
    };
  };
}
