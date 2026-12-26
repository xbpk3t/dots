{ inputs, mylib, ... }:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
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
