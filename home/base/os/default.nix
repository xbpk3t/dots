# OS 层：让单机作为 Unix 正常工作所需的用户态工具（系统面向，不是 shell）。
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
  cfg = config.modules.os.basePackages;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.os.basePackages.enable =
    lib.mkEnableOption "base OS/system CLI (compression / disk / HTTP tools)";

  config.home.packages = lib.optionals cfg.enable (
    g.os.system.archive
    ++ g.os.system.disk
    ++ g.os.http.clients
    ++ g.os.system.cli
    ++ g.os.shell-tools.lint
    ++ g.os.shell-tools.format
    ++ g.os.shell-tools.interactive
  );
}
