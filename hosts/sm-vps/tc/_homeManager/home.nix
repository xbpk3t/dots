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
      enable = true;
      tuicr.enable = false;
    };
    os = {
      sys-mon.tools.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };
  };
}
