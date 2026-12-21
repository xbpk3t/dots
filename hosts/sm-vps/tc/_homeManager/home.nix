# sm-vps-tc：dedicated VPS 用户态声明（standalone HM）。
#
# 组合在这里收口：
#   - group HM base（无 sops 副作用的公共项）
#   - home/core 全量（最小基线）
#   - 迁移到 home/base 的 opt-in 组
#   - secrets/default.nix
{ inputs, mylib, ... }:
{
  imports = [
    ../../../_base/sm-vps/home.nix
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
  ]
  ++ map mylib.relativeToRoot [
    "home/base/os/docker/cntr.nix"
    "home/base/os/docker/lazydocker.nix"
    "home/base/os/journalctl.nix"
    "home/base/os/taskfile.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/lazygit.nix"
    "home/base/works/devops/worktrunk.nix"
    "home/base/works/devops/gitlab.nix"
  ];

  modules = {
    mw.db.tools.enable = true;
    works.devops.git = {
      gh-extensions.enable = true;
      tui.enable = true;
      worktree.enable = true;
      extras.enable = true;
      commit.enable = true;
      security.enable = true;
      stats.enable = true;
      forge.enable = true;
    };
    os = {
      sys-mon.tools.enable = true;
      taskfile = {
        runner.enable = true;
        make.enable = true;
      };
      cntr.enable = true;
      lazydocker.enable = true;
    };
  };
}
