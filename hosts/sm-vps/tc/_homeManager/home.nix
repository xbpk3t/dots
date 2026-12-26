{ inputs, mylib, ... }:
{
  imports = [
    ../../_base/home.nix
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
  ]
  ++ map mylib.relativeToRoot [
    "home/base/os/docker/cntr.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/worktrunk.nix"
  ];

  modules = {
    works.devops.git = {
      enable = true;
      tuicr.enable = false;
    };
    os.cntr.enable = true;
  };
}
