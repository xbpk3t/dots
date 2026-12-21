# sm-vps-hk：共享 VPS 用户态声明（standalone HM）。
#
# 与 tc 的差异：
#   - 不 import home/core 全量（import-tree 会带进 zsh/gh/cntr → 引用 sops secrets）
#   - 显式 import 无 sops 引用的 home/core 子集
#   - 不挂 sops：共享机上不放主 age key，无需 secrets 解密
{ mylib, ... }:
{
  imports = [
    ../../../_base/sm-vps/home.nix
  ]
  ++ map mylib.relativeToRoot [
    "home/core/init.nix"
    "home/core/os/nh.nix"
    "home/core/os/networking.nix"
    "home/core/os/fzf.nix"
    "home/core/works/devops/git.nix"
    "home/core/os/shell/btop.nix"
    "home/base/works/devops/lazygit.nix"
    "home/base/os/journalctl.nix"
    "home/base/os/taskfile.nix"
    "home/base/os/docker/lazydocker.nix"
    "home/base/works/devops/gitlab.nix"
  ];

  modules = {
    os = {
      networking.enable = true;
      sys-mon.tools.enable = true;
      taskfile = {
        runner.enable = true;
        make.enable = true;
      };
      lazydocker.enable = true;
    };
    mw.db.tools.enable = true;
    works.devops.git = {
      tui.enable = true;
      extras.enable = true;
      commit.enable = true;
      security.enable = true;
      stats.enable = true;
      forge.enable = true;
    };
  };
}
