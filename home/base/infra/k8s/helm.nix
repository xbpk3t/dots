{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.infra.k8s.lsp;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  config = lib.mkMerge [
    {
      modules.langs.lsp.packages = lib.optionals cfg.enable g.infra.k8s.lsp;
    }
  ];
}
