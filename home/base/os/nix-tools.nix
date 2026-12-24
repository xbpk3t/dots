{
  config,
  inputs,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  cfgLsp = config.modules.os.nix-tools.lsp;
  cfgPackaging = config.modules.os.nix-tools.packaging;
  nt = config.modules.os.nix-tools;
  nixUnitLeaves = [
    nt.analysis
    nt.lint
    nt.lsp
    nt.packaging
  ];
  anyEnabled = lib.any (leaf: leaf.enable) nixUnitLeaves;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  config = lib.mkMerge [
    {

      modules.langs.lsp.packages = lib.optionals cfgLsp.enable g.os.nix-tools.lsp;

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
