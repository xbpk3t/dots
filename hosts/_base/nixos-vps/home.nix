{ inputs, mylib, ... }:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
  ];

  modules.os = {
    nh.enable = true;
    networking.enable = true;
  };
}
