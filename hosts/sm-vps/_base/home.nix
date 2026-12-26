{ inputs, mylib, ... }:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
  ]
  ++ map mylib.relativeToRoot [
    "home/core/init.nix"
    "home/core/os/nh.nix"
    "home/core/os/fzf.nix"
    "home/core/works/devops/git.nix"
    "home/core/os/shell/btop.nix"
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
