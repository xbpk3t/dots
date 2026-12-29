{ inputs, mylib, ... }:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
  ];

  modules = {
    mw.enable = true;

    os = {
      enable = true;
      container.docker.enable = false;
      nh.enable = true;
      lazydocker.enable = true;
    };
  };
}
