{ ... }:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    os.sesh.enable = true;
    AI.opencli.enable = true;
  };
}
