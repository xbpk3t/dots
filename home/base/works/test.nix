{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.works.test;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.works.test.enable = lib.mkEnableOption "load-test tools (k6 / vegeta / playwright)";

  config.home.packages = lib.optionals cfg.enable (g.works.test.stress ++ g.works.e2e.tools);
}
