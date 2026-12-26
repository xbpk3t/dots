{
  config,
  globals,
  hostMeta,
  inputs,
  lib,
  mylib,
  pkgs,
  stateVersion,
  userMeta,
  ...
}:
let
  inherit (globals.networking) nameservers;
  diskDevice = lib.attrByPath [ "disko" "devices" "disk" "vda" "device" ] "/dev/vda" config;
in
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    inputs.disko.nixosModules.disko
    (inputs.import-tree ../../../modules/nixos/os)
    (inputs.import-tree ../../../modules/nixos/infra)
    ./disko.nix
    ./hardware.nix
  ];

  assertions = [
    {
      assertion =
        let
          effective = config.boot.initrd.availableKernelModules ++ config.boot.initrd.kernelModules;
        in
        builtins.all (m: builtins.elem m effective) [
          "virtio_pci"
          "virtio_blk"
          "virtio_scsi"
          "virtio_net"
        ];
      message = ''
        VPS initrd 缺少 virtio 驱动：reboot 后会卡在 by-partlabel/NIXOS_ROOT。
        检查 hosts/nixos-vps/_base/hardware.nix 的 boot.initrd.*（见 2026-04-28 复盘）。
      '';
    }
  ];

  # VM 没有硬件 watchdog（启动日志：Failed to open any watchdog device）。
  # softdog 用内核定时器模拟 /dev/watchdog，systemd Manager 会周期性喂狗；
  # 用户态被内存回收饿死、PID1 也调度不上时，超时后由 softdog 强制重启。
  # 注意它依赖内核定时器，防不了内核彻底锁死；只是「活着但假死」的兜底。
  boot.kernelModules = [ "softdog" ];

  boot.loader = lib.mkIf config.modules.disk.vpsLayout.enable {
    systemd-boot.enable = lib.mkForce false;
    efi.canTouchEfiVariables = lib.mkForce false;
    efi.efiSysMountPoint = lib.mkForce "/boot/efi";
    grub = {
      enable = true;
      device = diskDevice;
      efiSupport = true;
      efiInstallAsRemovable = true;
    };
  };

  networking = {
    useDHCP = true;
    inherit nameservers;
    useHostResolvConf = lib.mkForce false;

    # VPS firewall policy。port 22 由 services.openssh.openFirewall 放行。
    firewall = {
      enable = true;
      logRefusedConnections = true;
    };
  };

  services = {
    resolved = {
      enable = true;
      settings.Resolve.FallbackDNS = nameservers;
    };

    cron.enable = lib.mkDefault false;

    # Tailscale SSH 已关闭（LUC-556 D 方案）：显式 --ssh=false，因为仅移除
    # flag 不会改 daemon 的持久偏好。所有 SSH 走 OpenSSH over tailnet。
    tailscale.extraSetFlags = [ "--ssh=false" ];
  };

  modules = {
    systemd.manager.watchdog = {
      enable = true;
      runtimeSec = "60s";
    };

    os = {
      oom.enable = true;
      fhs.enable = true;
      journald.enable = true;
      logind.enable = true;
      ntp.enable = true;
      openssh.enable = true;
      limits.enable = true;
      vm = {
        enable = true;
        forwardFilter.enable = true;
      };
    };

    networking = {
      tailscale = {
        enable = lib.mkDefault true;
        exitNode = lib.mkDefault false;
      };
      mihomo-client = {
        enable = lib.mkDefault false;
        extraRules = [
          "DOMAIN-SUFFIX,zhihu.com,DIRECT"
          "DOMAIN-SUFFIX,bilibili.com,DIRECT"
        ];
      };
    };

    infra = {
      comin.extraHealthUnits = [ "nezha-agent.service" ];

      fail2ban.enable = true;

      gatus.check = {
        enable = lib.mkDefault true;
        disk.enable = lib.mkDefault true;
        rebootPending.enable = lib.mkDefault true;
        comin.enable = lib.mkDefault config.modules.infra.comin.enable;
      };

      nix-tools = {
        enable = lib.mkDefault true;

        gc = {
          keepGenerations = 3;
          maxAge = "7d";
          dates = "*-*-* 04:00:00";
          minFree = 2000000000;
          maxFree = 8000000000;
          optimise = true;
        };
      };

      singbox-server.enable = lib.mkDefault false;

      nezha = {
        hub = {
          enable = lib.mkDefault (hostMeta.nezha.hub or false);
        };
        agent = {
          enable = true;
          server = mylib.fleet.nezha.server;
        };
      };
    };
  };

  nix = {
    settings.require-sigs = true;

  };

  fonts.fontconfig.enable = lib.mkDefault false;

  programs = {
    command-not-found.enable = lib.mkDefault false;
    nix-ld.enable = lib.mkDefault false;
  };

  hardware.enableRedistributableFirmware = lib.mkForce false;

  system = {
    autoUpgrade.enable = lib.mkForce false;
    stateVersion = lib.mkDefault stateVersion;
  };

  users.users = {
    ${userMeta.username} = {
      linger = true;
      openssh.authorizedKeys.keys = lib.mkAfter globals.auth.deployKeys;
    };
    root.openssh.authorizedKeys.keys = lib.mkAfter globals.auth.deployKeys;
  };

  documentation = {
    enable = lib.mkDefault false;
    doc.enable = lib.mkDefault false;
    info.enable = lib.mkDefault false;
    man.enable = lib.mkDefault false;

    # 关闭 NixOS options 文档生成（options.json），规避 make-options-doc
    # 派生出的 builtins.derivation context 警告。
    nixos.enable = lib.mkDefault false;
  };

  # headless VPS 只需要常用终端 terminfo；保持显式列表，避免 all-terminfo
  # 把桌面终端包也拖进 closure。
  environment = {
    enableAllTerminfo = lib.mkForce false;
    systemPackages = [
      pkgs.ghostty.terminfo
      pkgs.kitty.terminfo
      pkgs.tmux.terminfo
      pkgs.wezterm.terminfo
      pkgs.foot.terminfo
    ];
  };

  xdg = {
    autostart.enable = lib.mkDefault false;
    icons.enable = lib.mkDefault false;
    menus.enable = lib.mkDefault false;
    mime.enable = lib.mkDefault false;
    sounds.enable = lib.mkDefault false;
  };
}
