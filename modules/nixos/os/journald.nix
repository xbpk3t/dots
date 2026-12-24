{ config, lib, ... }:
let
  cfg = config.modules.os.journald;
in
{
  options.modules.os.journald.enable = lib.mkEnableOption "journald log policy";

  config.services.journald.settings.Journal = lib.mkIf cfg.enable {
    Storage = "persistent";
    Audit = "keep";
    ForwardToSyslog = config.services.rsyslogd.enable || config.services.syslog-ng.enable;
    RateLimitIntervalSec = "30s";
    RateLimitBurst = 10000;
    ForwardToConsole = false;
    Compress = "yes";
    Seal = "yes";
    SplitMode = "uid";
    SystemMaxUse = "1G";
    SystemKeepFree = "512M";
    SystemMaxFileSize = "128M";
    MaxFileSec = "1day";
    MaxRetentionSec = "14day";
    SyncIntervalSec = "5m";
    LineMax = "48K";
    ReadKMsg = "yes";
  };
}
