{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.vicinae;

  gnomeExtensionUuid = pkgs.gnomeExtensions.vicinae.extensionUuid;

  toggleBinding = "<Super>Return";
in
{
  options.modules.desktop.vicinae = {
    enable = lib.mkEnableOption "Vicinae launcher (GNOME integration included)";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      programs.vicinae = {
        enable = true;

        package = pkgs.vicinae;

        # GUI 里改设置不被 HM 覆盖。
        # 注意：settings 里声明的键仍然优先（通过 VICINAE_OVERRIDES），
        # 所以下面只声明「确定想要的」，其余留给 GUI。
        mutableSettings = true;

        systemd = {
          enable = true;
          autoStart = true;
        };

        enableFirefoxIntegration = false;

        extensions = [ ];

        settings = {

          pop_to_root_on_close = true;
          close_on_focus_loss = true;
          search_files_in_root = false;
          consider_preedit = true;

          global_shortcuts.toggle = "super+control+alt+shift+space";

          keybinding = "vim";

          updates.show_notice = false;

          telemetry.system_info = false;

          launcher_window = {
            layer_shell.enabled = true;
            rounding = 16;
            compact_mode.enabled = true;
            floating_status_bar = true;
          };
        };
      };

      dconf.settings = {
        "org/gnome/shell".enabled-extensions = [ gnomeExtensionUuid ];

        "org/gnome/settings-daemon/plugins/media-keys" = {
          custom-keybindings = [
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae/"
          ];
        };

        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae" = {
          name = "Vicinae";
          command = "${lib.getExe pkgs.vicinae} toggle";
          binding = toggleBinding;
        };
      };
    })
  ];
}
