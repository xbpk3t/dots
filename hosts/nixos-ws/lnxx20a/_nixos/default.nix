{ lib, ... }:
{
  # hardware.nix / vm.nix 由 import-tree 从本 class 目录收集。
  imports = [
    ../../_base
  ];

  boot.loader = {
    systemd-boot.enable = true;
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    timeout = 10;
  };

  # 关闭 Wi-Fi 自动省电（否则挂机后 SSH 会明显变卡）。
  networking.networkmanager.wifi.powersave = false;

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
