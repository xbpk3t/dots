{ pkgs, ... }:
let
  fontsData = import ../../../modules/fonts.nix { inherit pkgs; };
in
{
  # 修复 Chromium/Electron 应用字体模糊问题
  # 启用 stem darkening 以改善小字体在深色背景下的渲染
  # 参考: https://blog.aktsbot.in/no-more-blurry-fonts.html
  environment.sessionVariables = {
    FREETYPE_PROPERTIES = "cff:no-stem-darkening=0 autofitter:no-stem-darkening=0";
  };

  fonts = {
    enableDefaultPackages = false;
    fontDir.enable = true;

    packages = fontsData.desktop;

    fontconfig = {
      defaultFonts = {
        serif = [
          # family 名来自 pkgs.source-serif-pro 的 name table，不是包名。
          "Source Serif Pro"
          "Source Han Serif SC"
          "Source Han Serif TC"
        ];
        sansSerif = [
          "Source Sans Pro"
          "LXGW Neo XiHei"
          "Source Han Sans SC"
          "Source Han Sans TC"
        ];
        monospace = [
          "Maple Mono NF CN"
          "Source Han Mono SC"
          "Source Han Mono TC"
          # 西文。注意 nerd-fonts.jetbrains-mono 的实际 family 名带空格：
          # "JetBrainsMono Nerd Font Mono"，不是 "JetBrains Mono"。
          "JetBrainsMono Nerd Font Mono"
        ];
        emoji = [ "Noto Color Emoji" ];
      };

      antialias = true;

      hinting = {
        enable = true;
        style = "slight";
      };

      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };
    };
  };
}
