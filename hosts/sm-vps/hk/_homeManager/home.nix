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
      taskfile.enable = true;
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
