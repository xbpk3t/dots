{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.infra.k8s.lsp;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  config = lib.mkMerge [
    {
      # 注意：保持无条件 definition（空列表也算），否则选项 default 会重新生效。
      # Helm LSP 包，供 zed/helix 等 IDE 使用
      modules.langs.lsp.packages = lib.optionals cfg.enable g.infra.k8s.lsp;
    }
  ];
}
