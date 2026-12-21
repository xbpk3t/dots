{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.works.cicd;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.works.cicd.enable =
    lib.mkEnableOption "CI/CD tools (fluxcd / goreleaser / actionlint / zizmor)";

  config.home.packages = lib.optionals cfg.enable (
    g.works.cicd.gh-actions.lint ++ g.works.cicd.cd.tools ++ g.works.cicd.goreleaser.tools
  );
}
