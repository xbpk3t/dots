# OS baseline: 让单机作为 Unix 正常工作所需的用户态工具（系统面向，不是 shell）。
#
# 边界（防 bias）：
#   - 要用来维护这台机器（磁盘/压缩/gpg/ssh/网络诊断）→ 本层
#   - 只在交互式 shell 里用（bat/eza/fd/rg/zoxide）→ home/core/os
#   - 跨机服务（tailscale/mihomo/nezha）→ modules/nixos/infra
{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.os.baseline;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.os.baseline = {
    enable = lib.mkEnableOption "base OS/system CLI (compression / disk / HTTP tools)";

    archive.enable = lib.mkEnableOption "archive tools (ouch-rar / xz / zstd)" // {
      default = true;
    };

    disk.enable = lib.mkEnableOption "disk usage tools (dua / dysk)" // {
      default = true;
    };

    http.enable = lib.mkEnableOption "HTTP clients (curl / xh)" // {
      default = true;
    };

    shell-lint.enable = lib.mkEnableOption "shell lint/format (shellcheck / shfmt)" // {
      default = true;
    };

    interactive.enable = lib.mkEnableOption "interactive shell helper (gum)" // {
      default = true;
    };
  };

  config.home.packages = lib.optionals cfg.enable (
    lib.optionals cfg.archive.enable g.os.system.archive
    ++ lib.optionals cfg.disk.enable g.os.system.disk
    ++ lib.optionals cfg.http.enable g.os.http.clients
    ++ g.os.system.cli
    ++ lib.optionals cfg.shell-lint.enable (g.os.shell-tools.lint ++ g.os.shell-tools.format)
    ++ lib.optionals cfg.interactive.enable g.os.shell-tools.interactive
  );
}
