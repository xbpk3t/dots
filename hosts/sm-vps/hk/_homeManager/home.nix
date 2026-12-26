{ ... }:
{
  imports = [
    ../../_base/home.nix
  ];

  modules.works.devops.git = {
    tui.enable = true;
    extras.enable = true;
    commit.enable = true;
    security.enable = true;
    stats.enable = true;
    forge.enable = true;
  };
}
