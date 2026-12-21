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
  options.modules.works.cicd = {
    gh-actions.enable = lib.mkEnableOption "GitHub Actions lint (actionlint / zizmor)";

    fluxcd.enable = lib.mkEnableOption "Flux CD CLI (fluxcd / fluxcd-operator)";
  };

  config.home.packages =
    lib.optionals cfg.gh-actions.enable g.works.cicd.gh-actions.lint
    ++ lib.optionals cfg.fluxcd.enable g.works.cicd.fluxcd.tools;
}
