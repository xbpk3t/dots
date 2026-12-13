# sm-vps-hk：共享 VPS 用户态声明（standalone HM）。
#
# 与 tc 的差异：
#   - 不 import home/core 全量（scanPaths 会带进 zsh/gh/cntr → 引用 sops secrets）
#   - 显式 import 无 sops 引用的 home/core 子集
#   - 不挂 sops：共享机上不放主 age key，无需 secrets 解密
{ mylib, ... }:
{
  imports = [
    ../../_base/sm-vps/home.nix
  ]
  ++ map mylib.relativeToRoot [
    "home/core/init.nix"
    "home/core/os/nh.nix"
    "home/core/os/networking.nix"
    "home/core/os/fzf.nix"
    "home/core/works/devops/git.nix"
    "home/core/os/shell/btop.nix"
    "home/core/works/devops/lazygit.nix"
    "home/core/os/journalctl.nix"
    "home/core/os/shell/taskfile.nix"
    "home/core/mw/default.nix"
    "home/core/os/docker/lazydocker.nix"
  ];

  modules.os.networking.enable = true;
}
