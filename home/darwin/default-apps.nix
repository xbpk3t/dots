{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.darwin.default-apps;
in
{
  options.modules.darwin.default-apps.enable =
    lib.mkEnableOption "macOS default app associations (duti)";

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.duti
    ];

  };
}
