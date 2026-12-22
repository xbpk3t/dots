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
  # 原分组已拆成 facts leaf 开关：每个 slice 对应一个 modules.<path>.enable；
  # 这里按启用的 leaf 聚合 LSP 包。
  # 兼容原 groups.ts = compiler ++ lsp、groups.toml = yaml.format 的语义。
  lspSlices = {
    "langs.bash.lsp" = g.langs.bash.lsp;
    "langs.cpp.lsp" = g.langs.cpp.lsp;
    "langs.golang.lsp" = g.langs.golang.lsp;
    "langs.langs.api" = g.langs.langs.api;
    "langs.langs.general" = g.langs.langs.general;
    "langs.lua.lsp" = g.langs.lua.lsp;
    "langs.markdown.lsp" = g.langs.markdown.lsp;
    "langs.python.lsp" = g.langs.python.lsp;
    "langs.rust.lsp" = g.langs.rust.lsp;
    "langs.tex.lsp" = g.langs.tex.lsp;
    "langs.ts.compiler" = g.langs.ts.compiler;
    "langs.ts.lsp" = g.langs.ts.lsp;
    "langs.yaml.format" = g.langs.yaml.format;
    "langs.yaml.lsp" = g.langs.yaml.lsp;
    "langs.zig.lsp" = g.langs.zig.lsp;
  };
  enabledPkgs = lib.concatLists (
    lib.mapAttrsToList (
      path: ps:
      lib.optionals (lib.attrByPath (
        [ "modules" ] ++ lib.splitString "." path ++ [ "enable" ]
      ) false config) ps
    ) lspSlices
  );
in
{
  options.modules.langs.lsp.packages = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [ ];
    description = "Extra LSP packages appended by other modules (nix-tools / tf / helm / docker-cli).";
  };

  config = {
    # list option 的 default 会被任何 definition 顶掉；把组内包也作为
    # definition 参与合并，nix-tools/tf/helm 等模块追加的 LSP 才不会
    # 悄悄替换掉整组。
    modules.langs.lsp.packages = lib.mkBefore enabledPkgs;
  };
}
