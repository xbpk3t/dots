{
  pkgs,
  lib,
  config,
  ...
}:
{
  options.modules.os.system-packages.enable = lib.mkEnableOption "system-wide CLI baseline";

  config.environment.systemPackages = lib.optionals config.modules.os.system-packages.enable [
    # taskfile/kernel/Taskfile.yml 的 kernel:kill-port 要求 sudo fuser。
    pkgs.psmisc
    # 全仓无引用，暂不启用。
    # pkgs.systemd-manager-tui
  ];
}
