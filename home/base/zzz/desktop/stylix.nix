{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
with lib;
let
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  cfg = config.modules.desktop.stylix;
in
{
  imports = [
    inputs.stylix.homeModules.stylix
  ];

  options.modules.desktop.stylix = {
    enable = mkEnableOption "stylix theming";
  };

  config = lib.mkMerge [
    # stylix 的 HM module 在文件顶部无条件 import。若 overlays 保持默认开启，
    # useGlobalPkgs = true 的 host 会触发 "nixpkgs options are disabled" 断言，
    # 即使 modules.desktop.stylix 未启用（例如 headless VPS）。
    # 显式关闭 overlays，仅保留主题渲染能力。
    { stylix.overlays.enable = false; }

    (mkIf cfg.enable {
      stylix = {
        enable = mkDefault true;

        autoEnable = mkDefault true;
        enableReleaseChecks = false;

        polarity = "dark";

        # [2026-12-12] base16-schemes 是 nixpkgs 的 derivation：把 scheme 路径写进
        # 配置后，headless host 上 stylix target 求值时 readFile 一个未构建包内的
        # 文件 = IFD，`nix flake check`（禁 IFD，见 hydraJobs 的 darwin 腿）直接红。
        # 改用 stylix 自带的 tinted-schemes flake input——源码路径，无 IFD；
        # 文件在 base16/（不是 share/themes/）。
        base16Scheme = "${inputs.stylix.inputs.tinted-schemes}/base16/catppuccin-mocha.yaml";

        fonts = {
          monospace = {
            package = pkgs.nerd-fonts.jetbrains-mono;
            name = "JetBrainsMono Nerd Font Mono";
          };

          sizes = {
            applications = 12;
            terminal = 11;
            desktop = 12;
            popups = 12;
          };
        };

        targets = {
          rofi.enable = false;
          zed.enable = false;
          helix.enable = false;

          bat.enable = false;

          # autoEnable=true 时 stylix 会给「所有已实现 target」写主题文件，
          # 不检查本机是否安装对应 app。结果是 HOME 出现从未用过的路径，例如：
          #   blender → ~/.config/blender/{3.0–4.5}/…/Stylix.xml
          #   vencord → ~/.config/Vencord/themes/stylix.theme.css
          #   forge   → ~/.config/forge/stylesheet/…（GNOME 扩展，mac 无关）
          #   gedit / gtksourceview → ~/.local/share/…/styles/stylix.xml
          #   gtk → gtk-3/4 css、.gtkrc、~/.themes/adw-gtk3、flatpak overrides
          #   xresources → ~/.Xresources（mac 几乎无 X11 客户端）
          # 本机不用这些，显式关掉。常用 target（bat/btop/k9s/…）仍走 autoEnable。
          blender.enable = false;
          vencord.enable = false;
          forge.enable = false;
          gedit.enable = false;
          gtksourceview.enable = false;
          gtk.enable = false;
          xresources.enable = false;

          firefox.profileNames = [ "default" ];
        }
        // optionalAttrs isLinux {
          # Qt 主题化关闭：qtct target 会拉入 qt5ct/qt6ct/kvantum 等大包。
          qt.enable = false;
        }
        // optionalAttrs (!isLinux) {
          yazi.enable = false;
        };
      };

      # stylix 的 xresources target（stylix.targets.xresources.enable = false）
      # 在此版本未完全生效，仍会设置 xresources.properties。HM 的 xresources 模块
      # 无 enable 开关，有 properties 就会写出 .Xresources。直接覆盖为 null 阻止。
      xresources.properties = lib.mkForce null;

      home.packages =
        with pkgs;
        optionals isLinux [
          apple-cursor
        ];
    })
  ];
}
