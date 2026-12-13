{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.android;
in
{
  options.modules.os.android.enable = lib.mkEnableOption "Android tools (android-tools / scrcpy)";

  config.home.packages = lib.optionals cfg.enable (
    with pkgs;
    [
      android-tools
      scrcpy
    ]
  );
}
