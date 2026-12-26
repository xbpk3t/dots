{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfgPack = config.modules.os.nixos.pack;
  cfgNixUnit = config.modules.os.nixos.nix-unit;
in
{
  options.modules.os.nixos.nix-unit.enable = lib.mkEnableOption "nix-unit (run nix unit tests)";

  config = lib.mkMerge [
    {
      home.packages = lib.mkIf cfgNixUnit.enable [
        inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    }

    (lib.mkIf cfgPack.enable {
      programs.nix-init.enable = true;
    })
  ];
}
