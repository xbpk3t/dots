{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.works.devops.terraform.lsp;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  config = lib.mkMerge [
    {

      modules.langs.lsp.packages = lib.optionals cfg.enable g.works.devops.terraform.lsp;

      modules.works.devops.terraform.terranix.enable =
        lib.mkIf config.modules.works.devops.terraform.opentofu.enable (lib.mkDefault true);
    }
  ];
}
