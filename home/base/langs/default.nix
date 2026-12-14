{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.langs.basePackages;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # 分组开关：默认全开，保持其他 host 的现状；小配额 host 可按组裁剪。
  options.modules.langs.basePackages = {
    enable = lib.mkEnableOption "base language toolchain (gcc / cmake / lua / miller)";

    c.enable = lib.mkEnableOption "C/C++ toolchain (gcc / cmake)" // {
      default = true;
    };

    lua.enable = lib.mkEnableOption "Lua (lua / stylua)" // {
      default = true;
    };

    miller.enable = lib.mkEnableOption "miller (mlr)" // {
      default = true;
    };
  };

  config.home.packages = lib.optionals cfg.enable (
    lib.optionals cfg.c.enable g.langs.cpp.runtime
    ++ lib.optionals cfg.lua.enable g.langs.lua.runtime
    ++ lib.optionals cfg.miller.enable g.langs.langs.cli
  );
}
