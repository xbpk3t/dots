{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.desktop.tuptime;
in
{
  options.modules.desktop.tuptime.enable = lib.mkEnableOption "tuptime uptime tracker";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.tuptime ];

    services.tuptime = {
      enable = true;
      timer = {
        enable = true;
      };
    };
  };
}
