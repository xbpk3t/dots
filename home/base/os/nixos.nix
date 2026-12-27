{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfgNixUnit = config.modules.os.nixos.nix-unit;
in
{
  options.modules.os.nixos.nix-unit.enable = lib.mkEnableOption "nix-unit (run nix unit tests)";

  config = {
    home.packages = lib.mkIf cfgNixUnit.enable [
      inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
