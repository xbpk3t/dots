{ ... }:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    AI.opencli.enable = true;
  };
}
