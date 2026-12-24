{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.ananicy;
in
{
  options.modules.desktop.ananicy = {
    enable = lib.mkEnableOption "ananicy-cpp process priority tuning";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !config.modules.desktop.scx.enable;
        message = "modules.desktop.ananicy 与 modules.desktop.scx 是互斥实验，不要同时启用";
      }
    ];

    services.ananicy = {
      enable = true;
      package = pkgs.ananicy-cpp;
      rulesProvider = pkgs.ananicy-rules-cachyos;
    };
  };
}
