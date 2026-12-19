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
    "home/base/mw/db.nix"
    "home/base/os/docker/cntr.nix"
    "home/base/os/docker/lazydocker.nix"
    "home/base/os/journalctl.nix"
    "home/base/os/taskfile.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/gh-dash.nix"
    "home/base/works/devops/lazygit.nix"
    "home/base/works/devops/worktrunk.nix"
    "home/base/works/devops/git-extras.nix"
    "home/base/works/devops/gitlab.nix"
  ];

  modules = {
    mw.db.enable = true;
    devops = {
      gh.enable = true;
      lazygit.enable = true;
      worktrunk.enable = true;
      git-extras.enable = true;
      gitlab.enable = true;
    };
    os = {
      journalctl.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };
  };
}
