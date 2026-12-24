{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.hardening;
in
{
  options.modules.os.hardening = {
    enable = lib.mkEnableOption "system-level hardening (speechd / nix-daemon OOM / strict shell checks / nix-ld)";

    strictShellChecks = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable systemd.enableStrictShellChecks.

        ⚠ 这不是「一次性把问题暴露出来」：任何 shellcheck warning 都会让
        `nixos-rebuild` 直接失败，包括 nixpkgs 自己某些 unit 的历史遗留。
        所以先单机打开、修完再铺开，默认 false。
      '';
    };

    nixLd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Whether to enable programs.nix-ld with the fleet's default library set.
          Needed by prebuilt binaries (official Node builds, VS Code server,
          most vendor installers) on NixOS.
        '';
      };

      extraLibraries = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = "Additional libraries to expose through nix-ld.";
      };
    };

    appimage = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to register the AppImage binfmt handler.

        nixpkgs 已有 `programs.appimage.binfmt`，不要自己写 binfmt interpreter。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # speech-dispatcher 默认随 GNOME 拉进来，常驻约 700MiB（含依赖与语音数据）。
    # 本 fleet 不用屏幕阅读器；需要时在节点上单独打开。
    # 必须用 mkForce：GNOME 模块（nixos/modules/services/desktop-managers/gnome.nix）
    # 硬开 services.orca.enable = true，而 orca.nix 里是普通赋值
    # `services.speechd.enable = true;` —— 同优先级，普通赋值会直接冲突报错。
    # 注意这只关 speechd，不关 orca 本身；orca 需要 speechd 时在节点上覆盖回来。
    services.speechd.enable = lib.mkForce false;

    systemd.services.nix-daemon.serviceConfig.OOMScoreAdjust = lib.mkDefault (-350);

    systemd.enableStrictShellChecks = lib.mkDefault cfg.strictShellChecks;

    programs.nix-ld = lib.mkIf cfg.nixLd.enable {
      enable = true;
      libraries =
        (with pkgs; [
          stdenv.cc.cc.lib
          glibc
          zlib
          openssl
          curl
          libxml2
          libxcrypt
        ])
        ++ cfg.nixLd.extraLibraries;
    };

    programs.appimage = lib.mkIf cfg.appimage {
      enable = true;
      binfmt = true;
    };
  };
}
