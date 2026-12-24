{ config, lib, ... }:
let
  defaultDisk = "/dev/vda";
  # 用 mkDefault 便于在其他主机上重写磁盘设备名；不要退化成恒等函数，
  # 否则节点普通赋值会与这里冲突（必须 mkForce 才能覆盖）。
  mkDiskDevice = device: lib.mkDefault device;
  espLabel = "ESP";
  rootLabel = "NIXOS_ROOT";
  swapLabel = "NIXOS_SWAP";
  mountOptions = [
    "noatime"
    "nodiratime"
  ];
in
{
  options.modules.disk.vpsLayout.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Whether this host uses the VPS disk layout (ext4 root + swap on a single
      virtio disk, see this file).

      Defaults to true to preserve the historical behaviour of every nixos-vps
      node. Desktop-family bases ship their own layout, so a host that imports
      both bases (hosts/nixos-ws/vps) must keep exactly one of them enabled:
      both define `fileSystems."/"`, and leaving both on fails evaluation on
      conflicting fsType values.
    '';
  };

  config = {
    disko.devices = lib.mkIf config.modules.disk.vpsLayout.enable {
      disk.vda = {
        type = "disk";
        device = mkDiskDevice defaultDisk;
        content = {
          type = "gpt";
          partitions = {
            bios = {
              size = "1M";
              type = "EF02";
            };

            esp = {
              size = "512M";
              type = "EF00";
              label = espLabel;
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot/efi";
                mountOptions = [
                  "fmask=0077"
                  "dmask=0077"
                ];
              };
            };

            swap = {
              size = "2G";
              type = "8200";
              label = swapLabel;
              content = {
                type = "swap";
              };
            };

            root = {
              size = "100%";
              type = "8300";
              label = rootLabel;
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
                inherit mountOptions;
              };
            };
          };
        };
      };
    };

    fileSystems = lib.mkIf config.modules.disk.vpsLayout.enable {
      "/" = {
        device = "/dev/disk/by-partlabel/${rootLabel}";
        fsType = "ext4";
        options = mountOptions;
      };

      "/boot/efi" = {
        device = "/dev/disk/by-partlabel/${espLabel}";
        fsType = "vfat";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      };
    };

    swapDevices = lib.mkIf config.modules.disk.vpsLayout.enable [
      { device = "/dev/disk/by-partlabel/${swapLabel}"; }
    ];
  };
}
