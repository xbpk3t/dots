{
  globals,
  inputs,
  lib,
  mylib,
  stateVersion,
  ...
}:
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    (inputs.import-tree ../../../modules/nixos/os)
    (inputs.import-tree ../../../modules/nixos/desktop)
    (inputs.import-tree ../../../modules/nixos/hardware)
    (inputs.import-tree ../../../modules/nixos/infra)
    (mylib.relativeToRoot "secrets/default.nix")
    # disko 必须无条件 import：imports 在 module 求值前展开，条件依赖 config
    # 会触发 infinite recursion。布局本身在 disko.nix 里用 mkIf 控制生效与否。
    inputs.disko.nixosModules.disko
    ./disko.nix
  ];

  networking = {
    inherit (globals.networking) nameservers;
    useHostResolvConf = lib.mkForce false;
  };

  services.resolved = {
    enable = true;
    settings.Resolve.FallbackDNS = globals.networking.nameservers;
  };

  system.stateVersion = lib.mkDefault stateVersion;

  # rex 的个人 server 是 systemd user service：登录时起、登出时停。要让 Mac 随时
  # 连得回来，必须开 linger（等价 loginctl enable-linger）。只影响用户级 unit 的
  # 生命周期，不改变登录行为。
  users.users.${globals.identity.user.username}.linger = true;

  boot.enableContainers = true;

  modules = {
    hardware.bluetooth.enable = lib.mkDefault true;

    os.hardening.enable = lib.mkDefault true;

    os = {
      oom = {
        enable = true;
        extraPrefer = [
          "cargo"
          "rustc"
          "java"
        ];
        extraAvoid = [
          "gnome-shell"
          "gnome-session"
          "Xwayland"
          "dbus-daemon"
        ];
      };
      fhs.enable = true;
      journald.enable = true;
      logind.enable = true;
      ntp.enable = true;
      openssh.enable = true;
      vm.enable = true;
    };

    desktop = {
      gnome.enable = true;
      audio.enable = true;
      fcitx5.enable = true;
      openssh-desktop.enable = true;
      power.enable = lib.mkDefault true;
      peripherals.enable = lib.mkDefault true;
      security.enable = lib.mkDefault true;
      tuptime.enable = true;
      vm.enable = true;
    };

    infra.nix-tools = {
      enable = true;
      gc = {
        keepGenerations = lib.mkDefault 3;
        maxAge = lib.mkDefault "7d";
        dates = lib.mkDefault "daily";
      };
    };

    networking = {
      tailscale.enable = lib.mkDefault true;
      mihomo-client.enable = lib.mkDefault true;
    };

    infra.rustnet.enable = lib.mkDefault true;
  };
}
