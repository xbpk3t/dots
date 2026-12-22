{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.direnv.tools;
in
{
  config = lib.mkIf cfg.enable {
    # https://blog.therainisme.com/nixos

    # 历史 why（原 home.packages 注释）：nixpkgs 当前锁定版本里的 direnv-2.37.1 在 Darwin 上打包有回归：
    # package.nix 里强制 env.CGO_ENABLED = 0，但上游 GNUmakefile 在 Darwin 上又加
    # -linkmode=external，导致构建时报
    # "-linkmode=external requires external (cgo) linking, but cgo is not enabled"。
    # 在上游修复或锁版本回退前，先禁用 direnv / nix-direnv，避免 macos-ws-mba deploy 失败。
    # 注：当前代码仍启用 programs.direnv（历史注释与代码矛盾保留说明）；若该回归触发，
    # 关闭 os.direnv.tools leaf 或 programs.direnv 即可。
    # direnv / devbox / devenv：devbox/devenv 由 facts os.direnv.tools 安装。

    # 历史 why（原 programs.direnv 前注释）：见上面的 Darwin 构建回归说明；当时整块禁用，
    # 避免 HM 拉入 pkgs.direnv。
    programs.direnv = {
      enable = true;
      silent = false;
      #    loadInNixShell = true;

      package = pkgs.direnv;
      # 启用 nix-direnv 集成以提高性能
      nix-direnv = {
        enable = true;
        package = pkgs.nix-direnv;
      };

      #    direnvrcExtra = "";

      enableZshIntegration = true;

      # 自动允许 .envrc 文件（可选，安全考虑建议设为 false）
      # stdlib = ''
      # 自定义 stdlib 配置
      # '';

      config = {
        # 全局配置
        global = {
          # 禁用提示，避免干扰
          warn_timeout = "24h";
          # 设置缓存目录
          # cache_dir = "$HOME/.cache/direnv";
        };
      };
    };
  };
}
