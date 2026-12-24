{ lib, config, ... }:
let
  cfg = config.modules.darwin.power;
in
{
  options.modules.darwin.power.enable = lib.mkEnableOption "macOS power management settings";

  # Power management settings
  # Note: Most power settings in macOS are managed through System Preferences
  # or pmset command line tool. nix-darwin has limited power management options.
  # https://mynixos.com/nix-darwin/options/power

  config.power = lib.mkIf cfg.enable {
    restartAfterFreeze = true;
    # error: restarting after power failure is not supported on your machine. Please ensure that `power.restartAfterPowerFailure` is not set.
    # restartAfterPowerFailure = true;

    # restartAfterPowerFailure = false; # 断电后自动开机 [Option is not supported on all devices.] 我的机器不支持该key
    sleep = {
      # 允许电源键触发睡眠（macos本身默认就是短按电源键触发睡眠，所以使用true）
      allowSleepByPowerButton = true;

      # 20 分钟后系统睡眠
      computer = 20;
      # 5 分钟后屏幕关闭
      display = 5;
      # 15 分钟后硬盘睡眠
      # 控制机械盘空转后多久停转(sudo.is (https://www.sudo.is/docs/macos/))。SSD/NVMe 没有马达可停，所以“Put hard disks to sleep” 对内置 SSD 影响极小；多数资料称对 SSD 没收益，甚至可能因少数固件 bug 造成卡 (pcoutlet.com (https://pcoutlet.com/parts/storage-drives/what-is-put-hard-disks-to-sleep-when-possible))
      # 结论：对于SSD来说没用
      harddisk = 15;
    };
  };
}
