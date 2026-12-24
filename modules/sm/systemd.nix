# sm 轨 systemd 配置（journald + logind 等）。
# 映射自 modules/nixos/os/{journald,logind}.nix，但用 sm 能力面表达：
#   NixOS 的 services.journald / services.logind.settings → environment.etc 写
#   /etc/systemd/*.conf.d/ drop-in（distro systemd 自动读取）。
# 保持与 nixos 轨同语义，不接管服务单元、不 mask。
{ lib, config, ... }:
let
  cfg = config.modules.sm.systemd;
in
{
  _file = ./systemd.nix;

  options.modules.sm.systemd.enable =
    lib.mkEnableOption "systemd journald/logind drop-ins (sm track)";

  config = lib.mkIf cfg.enable {
    environment.etc."systemd/journald.conf.d/99-sm.conf".text = ''
      [Journal]
      Storage=persistent
      Compress=yes
      Seal=yes
      SplitMode=uid
      SystemMaxUse=1G
      SystemKeepFree=512M
      SystemMaxFileSize=128M
      MaxFileSec=1day
      MaxRetentionSec=14day
      RateLimitIntervalSec=30s
      RateLimitBurst=10000
      SyncIntervalSec=5m
      LineMax=48K
      ReadKMsg=yes
    '';

    environment.etc."systemd/logind.conf.d/99-sm.conf".text = ''
      [Login]
      NAutoVTs=2
      ReserveVT=1
    '';
  };
}
