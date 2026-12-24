{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.systemd.manager.watchdog;
in
{
  options.modules.systemd.manager.watchdog = with lib; {
    enable = mkEnableOption ''
      启用 systemd Manager watchdog 基线。
      注意：这里配置的是 systemd Manager 的 *WatchdogSec，不是 services.watchdogd。
    '';

    runtimeSec = mkOption {
      type = types.str;
      default = "15s";
      description = ''
        RuntimeWatchdogSec 的默认值。
        当底层 hardware/virtual watchdog 可用时，systemd 会按该周期喂狗；
        若系统长时间卡死未喂狗，firmware/hypervisor 可触发自动重启。
      '';
    };

    rebootSec = mkOption {
      type = types.str;
      default = "30s";
      description = ''
        RebootWatchdogSec 的默认值。
        用于 shutdown/reboot 流程长时间卡住时的兜底超时。
      '';
    };

    kexecSec = mkOption {
      type = types.str;
      default = "1m";
      description = ''
        KExecWatchdogSec 的默认值。
        用于 kexec 切换后系统无响应时的兜底超时。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.settings.Manager = {
      RuntimeWatchdogSec = lib.mkDefault cfg.runtimeSec;
      RebootWatchdogSec = lib.mkDefault cfg.rebootSec;
      KExecWatchdogSec = lib.mkDefault cfg.kexecSec;
    };
  };
}
