{
  lib,
  config,
  ...
}:
let
  cfg = config.modules.desktop.gnome or { enable = false; };
in
{
  options.modules.desktop.gnome = {
    enable = lib.mkEnableOption "Home-layer tweaks for GNOME session";
  };

  config = lib.mkIf cfg.enable {

    dconf.settings = {
      "org/gnome/desktop/input-sources" = {
        xkb-options = [ "caps:ctrl_modifier" ];
      };

      "org/gnome/desktop/peripherals/touchpad" = {
        tap-to-click = true;
        natural-scroll = true;
      };

      "org/gnome/mutter" = {
        experimental-features = [ "scale-monitor-framebuffer" ];
      };

      "org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = [
          "appindicatorsupport@rgcjonas.gmail.com"
          "clipboard-indicator@tudmotu.com"
          "dash-to-dock@micxgx.gmail.com"
          "tiling-assistant@leleat-on-github"
          "caffeine@patapon.info"
          "user-theme@gnome-shell-extensions.gcampax.github.com"
          "Vitals@CoreCoding.com"
          "blur-my-shell@aunetx"
          "gsconnect@andyholmes.github.io"
        ];
      };

      # 夜灯：22:00–07:00，3800K
      # ⚠ night-light-temperature 的 gschema 类型是 **u (uint32)**，而 HM 的
      # gvariant.mkValue 把 Nix int 一律当 int32 渲染。dconf 遇到类型不匹配会
      # **默默丢弃**写入值（表现为夜灯一直用默认温度），所以必须显式 mkUint32。
      # 同 block 的 schedule-from/to 是 double，保持裸 float 即可。
      "org/gnome/settings-daemon/plugins/color" = {
        night-light-enabled = true;
        night-light-schedule-from = 22.0;
        night-light-schedule-to = 7.0;
        night-light-temperature = lib.hm.gvariant.mkUint32 3800;
      };

      "org/gnome/settings-daemon/plugins/power" = {
        sleep-inactive-ac-timeout = 3600;
      };

      "org/gnome/shell/extensions/dash-to-dock" = {
        dock-fixed = false;
        dock-position = "BOTTOM";
        intellihide = true;
      };
    };
  };
}
