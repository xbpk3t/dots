{ config, lib, ... }:
{
  options.modules.disk.desktopLayout.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Whether this host uses the desktop disk layout (btrfs + four subvolumes,
      pure UEFI, see this file).

      The layout lives in the desktop base because every desktop-class machine
      shares it; the device name stays a node-level fact
      (`disko.devices.disk.main.device`).
    '';
  };

  config = lib.mkIf config.modules.disk.desktopLayout.enable {
    disko.devices.disk.main = {
      type = "disk";
      device = lib.mkDefault "/dev/nvme0n1";
      content = {
        type = "gpt";
        partitions = {
          esp = {
            # 1G：systemd-boot 要同时放多个 generation 的 kernel+initrd。
            size = "1G";
            type = "EF00";
            label = "ESP";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          root = {
            size = "100%";
            type = "8300";
            label = "NIXOS_ROOT";
            content = {
              type = "btrfs";
              extraArgs = [ "-f" ];
              mountOptions = [
                "compress=zstd:3"
                "noatime"
              ];
              subvolumes = {
                "@root" = {
                  mountpoint = "/";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
                "@home" = {
                  mountpoint = "/home";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
                "@nix" = {
                  mountpoint = "/nix";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
                "@log" = {
                  mountpoint = "/var/log";
                  mountOptions = [
                    "compress=zstd:3"
                    "noatime"
                  ];
                };
              };
            };
          };
        };
      };
    };
  };
}
