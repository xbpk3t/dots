{
  config,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  g = mylib.pkgsMeta { inherit pkgs; };
  lspSlices = {
    "langs.markdown.lsp" = g.langs.markdown.lsp;
    "langs.yaml.lsp" = g.langs.yaml.lsp;
    # taplo 同时承担 TOML formatter 与 LSP server。
    "langs.toml.format" = g.langs.toml.format;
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
    description = "Extra LSP packages for Zed (markdown-oxide, yayamlls, taplo).";
  };

  config = {
    # list option 的 default 会被任何 definition 顶掉；把组内包也作为
    # definition 参与合并，以后追加的 LSP 包不会被整组替换。
    modules.langs.lsp.packages = lib.mkBefore enabledPkgs;
  };
}
