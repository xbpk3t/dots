{
  config,
  inputs,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  cfgLsp = config.modules.os.nix-tools.lsp;
  cfgPackaging = config.modules.os.nix-tools.packaging;
  nt = config.modules.os.nix-tools;
  # cli/deadnix 由 nh.nix 默认打开，format 由 treefmt 默认打开；nix-unit 只随
  # nix-tools 自己的核心 leaves 安装，避免只有 nh/treefmt 的 host 多装 nix-unit。
  anyEnabled = nt.lint.enable || nt.lsp.enable || nt.packaging.enable || nt.analysis.enable;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # host:
  #   modules.infra.nix-tools.enable = true;（旧开关；现按 os.nix-tools.* leaves 开关）
  config = lib.mkMerge [
    {

      # Nix LSP 包，供 zed/helix 等 IDE 使用
      modules.langs.lsp.packages = lib.optionals cfgLsp.enable g.os.nix-tools.lsp;

      # Nix/NixOS 开发与调试常用 CLI
      # inputs.nix-unit 是 flake input exception，保持在这里；其余叶包由 home/pkgs.nix 统一安装。
      # 旧模块在 group enable 时无条件装 nix-unit；这里任一 nix-tools leaf 启用即保留。
      home.packages = lib.mkIf anyEnabled [
        inputs.nix-unit.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    }

    (lib.mkIf cfgPackaging.enable {
      programs.zsh.shellAliases = {
        # noogle-search 是 nixpkgs 中的实际可执行文件名；补一个更直观的入口。
        noogle = "noogle-search";
      };

      # nix-init: Nix 包起稿工具
      programs.nix-init.enable = true;
    })
  ];
}
