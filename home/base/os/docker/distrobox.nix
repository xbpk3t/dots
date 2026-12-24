{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.distrobox;
in
{
  options.modules.os.distrobox.enable = lib.mkEnableOption "distrobox (Linux only)";

  config.programs.distrobox = lib.mkIf cfg.enable {
    enable = pkgs.stdenv.hostPlatform.isLinux;
    package = pkgs.distrobox;

    enableSystemdUnit = false;

  };
}
