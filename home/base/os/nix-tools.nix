{
  config,
  inputs,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  cfg = config.modules.infra.nix-tools;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # host:
  #   modules.infra.nix-tools.enable = true;

  options.modules.infra.nix-tools = with lib; {
    enable = mkEnableOption "Nix/NixOS dev tools (nvfecher / nixfmt / nix-unit / nix-tree 等)";

    packaging.enable = mkEnableOption "Nix packaging tools (noogle-search / nvfetcher / crane / nurl / nix-init)";

    analysis.enable = mkEnableOption "Nix build analysis tools (nixtract / hydra-check / nix-melt / nix-tree / nix-converter)";
  };

  config = lib.mkIf cfg.enable {
    # Nix LSP 包，供 zed/helix 等 IDE 使用
    modules.langs.lsp.packages = g.os.nix-tools.lsp;

    # Nix/NixOS 开发与调试常用 CLI
    home.packages =
      lib.optionals cfg.packaging.enable g.os.nix-tools.packaging
      ++ g.os.nix-tools.format
      ++ g.os.nix-tools.lint
      ++ [
        inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
      ]
      ++ lib.optionals cfg.analysis.enable g.os.nix-tools.analysis;

    programs.zsh.shellAliases = lib.mkIf cfg.packaging.enable {
      # noogle-search 是 nixpkgs 中的实际可执行文件名；补一个更直观的入口。
      noogle = "noogle-search";
    };

    # nix-init: Nix 包起稿工具
    programs.nix-init.enable = cfg.packaging.enable;
  };
}
