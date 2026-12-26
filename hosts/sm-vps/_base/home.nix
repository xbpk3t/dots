{ mylib, ... }:
{
  imports = map mylib.relativeToRoot [
    "home/core/init.nix"
    "home/core/os/nh.nix"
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
    mw.db.tools.enable = true;

    os = {
      nh.enable = true;
      system.monitor.enable = true;
      build-tool.enable = true;
      lazydocker.enable = true;
    };
  };
}
