{ lib, ... }:
{
  # hardware.nix / vm.nix 由 import-tree 从本 class 目录收集。
  imports = [
    ../../../_base/nixos-desktop
  ];

  users.users.test = {
    isNormalUser = true;
    home = "/home/test";
    description = "placeholder second user (LUC-645 Phase 5)";
  };

  boot.loader = {
    systemd-boot.enable = true;
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    timeout = 10;
  };

  networking = {
    # GNOME Wi-Fi 依赖 NetworkManager。
    #
    # 注意：dns 值最终会被 modules/nixos/infra/mihomo-client.nix mkForce 成
    # "none"（桌面层默认开 mihomo，NM 不能改 resolv.conf，否则 DHCP DNS 会绕过
    # TUN）。这里保留 systemd-resolved 是为了不依赖 mihomo 模块时的自解释性；
    # 若以后关掉 mihomo，删掉本文件的 dns 行即可回到默认。
    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      # 关闭 Wi-Fi 自动省电（否则挂机后 SSH 会明显变卡）。
      wifi.powersave = false;
    };
  };

  # 永不睡眠：只阻断 suspend/hibernate，不影响 poweroff / 桌面关机。
  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowSuspendThenHibernate = "no";
    AllowHybridSleep = "no";
  };

  services = {
    # 合盖/电源键不再尝试挂起，避免"尝试挂起被拒绝"的黑屏/提示。
    logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchDocked = "ignore";
      HandlePowerKey = "ignore";
    };

    cron = {
      enable = true;
      mailto = lib.mkDefault "";
    };
  };

}
