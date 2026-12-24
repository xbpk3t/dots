{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.peripherals;
in
{
  options.modules.desktop.peripherals = {
    enable = lib.mkEnableOption "desktop peripherals (fwupd / thermald / printing / sane / fprintd)";

    printing.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "CUPS + gutenprint/cups-filters. Needs avahi (already on in base).";
    };

    scanning.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "SANE backends for USB/network scanners.";
    };

    fingerprint.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        fprintd for fingerprint login/sudo. Harmless on machines without a
        reader: the daemon starts but no device is enumerated. Set false if
        you do not want the extra closure.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # 散热：Intel 专属，补 TLP 不覆盖的热控策略；非 Intel 机器上服务自行退出。
    services = {
      fwupd.enable = true;
      thermald.enable = true;

      printing = lib.mkIf cfg.printing.enable {
        enable = true;
        drivers = with pkgs; [
          gutenprint
          cups-filters
        ];
      };

      fprintd.enable = lib.mkIf cfg.fingerprint.enable true;
    };

    hardware.sane.enable = lib.mkIf cfg.scanning.enable true;
  };
}
