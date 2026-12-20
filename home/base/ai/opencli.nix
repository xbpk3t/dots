{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.opencli;
in
{
  options.modules.AI.opencli.enable =
    lib.mkEnableOption "OpenCLI (website-to-CLI browser automation)";

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.opencli ];
  };
}
