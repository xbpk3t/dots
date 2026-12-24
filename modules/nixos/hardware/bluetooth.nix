{
  lib,
  config,
  ...
}:
with lib;
let
  cfg = config.modules.hardware.bluetooth;
in
{
  options.modules.hardware.bluetooth.enable = mkEnableOption "Bluetooth (BlueZ) hardware support";

  config = mkIf cfg.enable {
    # Experimental：显示已连接设备的电量；FastConnectable：重连更快，代价是略增待机功耗。
    # 不写 Policy.AutoEnable：NixOS 的 bluetooth 模块已把它默认成 cfg.powerOnBoot（默认 true）。
    # 想关自动启用就设 hardware.bluetooth.powerOnBoot = false，不要直接覆盖 INI。
    hardware.bluetooth = {
      enable = true;
      settings.General = {
        Experimental = true;
        FastConnectable = true;
      };
    };
  };
}
