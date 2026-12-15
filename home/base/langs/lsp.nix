{
  config,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  g = mylib.pkgsMeta { inherit pkgs; };
  # 按语言分组，host 用 `groups` 选自己需要的。默认是全组（其他 host 行为不变），
  # 但显式设置过 groups 的 host（如小配额 PA）不会被以后新增的组悄悄拖大。
  groups = {
    go = g.langs.golang.lsp;
    rust = g.langs.rust.lsp;
    zig = g.langs.zig.lsp;
    c = g.langs.cpp.lsp;
    ts = g.langs.ts.compiler ++ g.langs.ts.lsp;
    yaml = g.langs.yaml.lsp;
    bash = g.langs.bash.lsp;
    lua = g.langs.lua.lsp;
    tex = g.langs.tex.lsp;
    markdown = g.langs.markdown.lsp;
    toml = g.langs.yaml.format;
    python = g.langs.python.lsp;
    api = g.langs.langs.api;
    general = g.langs.langs.general;
  };

  cfg = config.modules.langs.lsp;

  enabledPkgs = lib.concatLists (
    lib.mapAttrsToList (name: ps: lib.optionals (builtins.elem name cfg.groups) ps) groups
  );
in
{
  options.modules.langs.lsp = with lib; {
    enable = mkEnableOption "Enable common LSP/toolchain packages";

    groups = mkOption {
      type = types.listOf (types.enum (builtins.attrNames groups));
      default = builtins.attrNames groups;
      description = ''
        LSP groups to install (${lib.concatStringsSep ", " (builtins.attrNames groups)}).
        Defaults to every group; set it explicitly on hosts that only need a few.
      '';
    };

    packages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Extra LSP packages appended by other modules (nix-tools / tf / helm).";
    };
  };

  config = lib.mkIf cfg.enable {
    # list option 的 default 会被任何 definition 顶掉；把组内包也作为
    # definition 参与合并，nix-tools/tf/helm 等模块追加的 LSP 才不会
    # 悄悄替换掉整组。
    modules.langs.lsp.packages = lib.mkBefore enabledPkgs;

    home.packages = cfg.packages;
  };
}
