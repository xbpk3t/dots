{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.langs.markdown;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.langs.markdown.enable = lib.mkEnableOption "Markdown tools (mdq / rumdl)";

  config.home = lib.mkIf cfg.enable {
    packages = g.langs.markdown.lint ++ g.langs.markdown.tools;
  };
}
