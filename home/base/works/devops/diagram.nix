{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.diagram;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.diagram.enable = lib.mkEnableOption "graphviz (lightweight graph renderer)";

  # 重型 diagram 套件在 modules.os.diagram；这里只装 graphviz。
  config = lib.mkIf cfg.enable {
    home.packages = g.os.diagram.graph;
  };
}
