{
  pkgs,
  lib,
  config,
  mylib,
  ...
}:
let
  cfg = config.modules.desktop.power;
  powerProfile = mylib.desktopPowerProfile;

  # TLP's profile identifiers. The parameter suffixes are _AC/_BAT/_SAV, but
  # the values below are what TLP_PROFILE_AC/BAT/DEFAULT expect.
  profileToTlp = {
    steady = "SAV";
    bal = "BAL";
    perf = "PRF";
  };

  commonSettings = {
    START_CHARGE_THRESH_BAT0 = cfg.chargeThreshold.start;
    STOP_CHARGE_THRESH_BAT0 = cfg.chargeThreshold.stop;
    RESTORE_THRESHOLDS_ON_BAT = 1;

    # Bluetooth mice disconnect quickly with autosuspend; keep it off.
    USB_AUTOSUSPEND = 0;

    # Device-level power management. power-saver falls back to the _BAT value
    # for features that have no _SAV parameter.
    RUNTIME_PM_ON_AC = "on";
    RUNTIME_PM_ON_BAT = "auto";
    SATA_LINKPWR_ON_AC = "med_power_with_dipm";
    SATA_LINKPWR_ON_BAT = "min_power";
    SOUND_POWER_SAVE_ON_AC = 0;
    SOUND_POWER_SAVE_ON_BAT = 1;
  };
in
{
  options.modules.desktop.power.enable =
    lib.mkEnableOption "desktop power management (TLP / upower / powertop)";

  options.modules.desktop.power = {
    acProfile = lib.mkOption {
      type = lib.types.enum [
        "steady"
        "bal"
        "perf"
      ];
      default = "bal";
      description = ''
        TLP profile used while on AC. steady/bal/perf map to TLP's
        power-saver/balanced/performance profiles; the GNOME power panel can
        still switch at runtime.
      '';
    };

    batteryProfile = lib.mkOption {
      type = lib.types.enum [
        "steady"
        "bal"
        "perf"
      ];
      default = "steady";
      description = "TLP profile used while on battery.";
    };

    defaultProfile = lib.mkOption {
      type = lib.types.enum [
        "steady"
        "bal"
        "perf"
      ];
      default = "bal";
      description = "TLP profile used when autoSwitch = \"off\" or no power supply is detected.";
    };

    autoSwitch = lib.mkOption {
      type = lib.types.enum [
        "smart"
        "auto"
        "off"
      ];
      default = "smart";
      description = ''
        TLP_AUTO_SWITCH. smart (2) keeps a profile selected manually in the
        GNOME power panel across charger plug/unplug; auto (1) always switches
        to acProfile/batteryProfile; off (0) never switches and uses
        defaultProfile.
      '';
    };

    # 充电阈值。TLP 把它写进 BAT0 的 charge_control_*；固件不支持的机器
    # 只会忽略，不会报错（所以 mini PC / VPS 开着也不会炸）。
    chargeThreshold = {
      start = lib.mkOption {
        type = lib.types.ints.between 0 100;
        default = 75;
        description = ''
          START_CHARGE_THRESH_BAT0：电池降到这个百分比以下才开始充。
          默认 75：日常插电时把电池停在 75–80%，避免长期满电存放。
        '';
      };

      stop = lib.mkOption {
        type = lib.types.ints.between 0 100;
        default = 80;
        description = "STOP_CHARGE_THRESH_BAT0：充到这个百分比就停（必须 ≥ start）。";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.powertop ];

    assertions = [
      {
        assertion = cfg.chargeThreshold.start <= cfg.chargeThreshold.stop;
        message = "modules.desktop.power.chargeThreshold.start 必须 <= stop";
      }
    ];

    services = {
      # TLP owns CPU/platform profiles; PPD must stay off or the two fight.
      # tlp-pd exposes the PPD-compatible D-Bus API, so GNOME's power panel
      # still gets performance/balanced/power-saver.
      power-profiles-daemon.enable = false;

      upower.enable = true;

      tlp = {
        enable = true;
        pd.enable = true;

        settings =
          commonSettings
          // {
            TLP_PROFILE_AC = profileToTlp.${cfg.acProfile};
            TLP_PROFILE_BAT = profileToTlp.${cfg.batteryProfile};
            TLP_PROFILE_DEFAULT = profileToTlp.${cfg.defaultProfile};
            TLP_AUTO_SWITCH =
              {
                smart = 2;
                auto = 1;
                off = 0;
              }
              .${cfg.autoSwitch};
          }
          // powerProfile.mkSettings [
            "perf"
            "bal"
            "steady"
          ];
      };
    };

    # TLP owns the governor. Keep powerManagement enabled for the rest of the
    # NixOS integration, but do not let it set a global governor too.
    powerManagement = {
      enable = true;
      cpuFreqGovernor = null;
      powertop.enable = false;
    };
  };
}
