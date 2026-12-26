{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfgPack = config.modules.os.nixos.pack;
  nt = config.modules.os.nixos;
  nixUnitLeaves = [
    nt.analysis
    config.modules.langs.nix.lint
    # config.modules.langs.nix.lsp
    nt.pack
  ];
  anyEnabled = lib.any (leaf: leaf.enable) nixUnitLeaves;
in
{
  config = lib.mkMerge [
    {
      home.packages = lib.mkIf anyEnabled [
        inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    }

    (lib.mkIf cfgPack.enable {
      programs.nix-init.enable = true;
    })
  ];
}
