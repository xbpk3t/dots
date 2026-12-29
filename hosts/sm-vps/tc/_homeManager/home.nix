{ inputs, mylib, ... }:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
  ]
  ++ map mylib.relativeToRoot [
    "home/base/os/docker/cntr.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/worktrunk.nix"
  ];

  modules = {
    mw.enable = true;

    os = {
      enable = true;
      container.enable = false;
    };

    works.devops.git = {
      enable = true;
      cr.enable = false;
    };
  };
}
