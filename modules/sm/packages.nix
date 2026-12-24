{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.sm.packages;
in
{
  _file = ./packages.nix;

  options.modules.sm.packages.enable = lib.mkEnableOption "sm baseline packages";

  config.environment.systemPackages = lib.optionals cfg.enable [
    pkgs.hello
  ];
}
