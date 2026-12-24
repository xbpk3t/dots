{ lib, config, ... }:
let
  cfg = config.modules.os.logind;
in
{
  options.modules.os.logind.enable = lib.mkEnableOption "logind settings";

  config.services.logind.settings.Login = lib.mkIf cfg.enable {
    NAutoVTs = 2;
    ReserveVT = 1;
  };
}
