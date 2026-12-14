{
  pkgs,
  ...
}:
{
  # 模块文件由 import-tree 收集；本文件只保留 os 层固定包。
  environment.systemPackages = with pkgs; [
    psmisc
    systemd-manager-tui
  ];
}
