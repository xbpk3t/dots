{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.mw.db;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.mw.db.enable =
    lib.mkEnableOption "database client tools (sqlite / duckdb / csvkit)";

  config = lib.mkIf cfg.enable {
    home.packages = g.mw.db.tools;
  };
}
