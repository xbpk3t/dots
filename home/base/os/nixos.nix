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
  config = {
    home.packages = lib.mkIf cfgNixUnit.enable [
      inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
