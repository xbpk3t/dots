{
  config,
  lib,
  pkgs,
  ...
}:
with lib;
let
  cfg = config.modules.desktop.ghostty;
  ghosttySettings = {
    scrollback-limit = 10000;

    confirm-close-surface = false;

    background-opacity = "1";
    background-blur = false;
    unfocused-split-opacity = "1";

    window-padding-x = 4;

    theme = "Apple System Colors";

    font-family = [
      "JetBrainsMono Nerd Font Mono"
      "PingFang SC"
    ];
    grapheme-width-method = "unicode";

    clipboard-read = "allow";
    clipboard-write = "allow";

    copy-on-select = "clipboard";

    cursor-style = "bar";

    cursor-style-blink = true;

    quick-terminal-position = "right";
    quick-terminal-size = "45%";
    quick-terminal-screen = "main";
    quick-terminal-autohide = true;

    keybind = [
      "ctrl+shift+d=inspector:toggle"

      "ctrl+shift+c=copy_to_clipboard"
      "ctrl+shift+v=paste_from_clipboard"

      # 修复 fixterm 与 zsh ^[ 的冲突
      # https://github.com/ghostty-org/ghostty/discussions/5071
      "ctrl+left_bracket=text:\\x1b"

      "ctrl+shift+minus=decrease_font_size:1"
      "ctrl+shift+plus=increase_font_size:1"
      "ctrl+shift+0=reset_font_size"

      "super+grave_accent=toggle_quick_terminal"

      "ctrl+shift+e=unbind"
      "ctrl+shift+n=unbind"
      "ctrl+shift+t=unbind"
    ];

  };
in
{
  options.modules.desktop.ghostty = {
    enable = mkEnableOption "ghostty terminal";
  };

  config = mkIf (cfg.enable || pkgs.stdenv.hostPlatform.isDarwin) (mkMerge [
    (mkIf pkgs.stdenv.hostPlatform.isDarwin {
      # !!! macOS 上 nixpkgs 的 ghostty 包不受支持，通过 Brew Cask 安装。
      #     但配置文件通过 Nix 统一管理（ghostty 和 cmux 共享）。
      xdg.configFile."ghostty/config" = {
        force = true;
        text = generators.toKeyValue {
          listsAsDuplicateKeys = true;
        } ghosttySettings;
      };
    })

    (mkIf pkgs.stdenv.hostPlatform.isLinux {
      programs.ghostty = {
        enable = true;
        package = pkgs.ghostty;
        installVimSyntax = true;
        installBatSyntax = true;
        enableZshIntegration = true;
        settings = ghosttySettings;
      };
    })
  ]);
}
