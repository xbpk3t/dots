{ ... }:
{
  imports = [
    ../../_base/home.nix
  ];

  modules.works.devops.git = {
    tui.enable = true;
    tools.enable = true;
    commit.enable = true;
    security.enable = true;
    stats.enable = true;
    glab.enable = true;
  };
}
