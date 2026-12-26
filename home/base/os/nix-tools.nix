{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfgPackaging = config.modules.os.nix-tools.packaging;
  nt = config.modules.os.nix-tools;
  nixUnitLeaves = [
    nt.analysis
    config.modules.langs.nix.lint
    # config.modules.langs.nix.lsp
    nt.packaging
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

    (lib.mkIf cfgPackaging.enable {
      programs.zsh.shellAliases = {
        noogle = "noogle-search";
      };

      programs.nix-init.enable = true;
    })
  ];
}
