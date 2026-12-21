{
  lib,
  ...
}:
{
  # 网络诊断工具 — tcpdump 现由 facts os.network.tools 安装（见 lib/meta/facts/pkgs.nix）；
  # openssl 现由 facts infra.baseline.tools 安装。
  options.modules.os.networking.enable = lib.mkEnableOption "Networking diagnostic tools (tcpdump)";
}
