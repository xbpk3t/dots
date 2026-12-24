{ lib, pkgs, ... }:
{

  # 固件与 CPU 微码：笔记本必需。缺固件会导致 Wi-Fi/蓝牙/显卡异常，
  # 缺微码则拿不到已知 CPU 漏洞的缓解补丁。VPS 层显式 mkForce false，不受影响。
  hardware = {
    enableRedistributableFirmware = lib.mkDefault true;

    cpu = {
      intel.updateMicrocode = lib.mkDefault true;
      amd.updateMicrocode = lib.mkDefault true;
    };

    graphics.extraPackages = with pkgs; [
      intel-media-driver
      vpl-gpu-rt
    ];
  };

  # fileSystems 归 disko 所有（hosts/_base/nixos-desktop/disko.nix）。
  # 这里不能再声明 fileSystems."/" 或 "/boot"：disko 会自己生成，两份定义会在
  # fsType/device 上直接冲突（by-label vs by-partlabel）。
  swapDevices = [ ];

  nixpkgs.hostPlatform = "x86_64-linux";
}
