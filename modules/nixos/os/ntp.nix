{ lib, config, ... }:
let
  cfg = config.modules.os.ntp;
in
{
  options.modules.os.ntp.enable = lib.mkEnableOption "NTP / timesyncd configuration";

  config = lib.mkIf cfg.enable {
    networking.timeServers = [
      "ntp.aliyun.com"
      "ntp.tencent.com"
    ];

    services.timesyncd.enable = lib.mkDefault true;

    environment.etc.hosts.mode = "0644";
  };
}
