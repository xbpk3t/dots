{ pkgs, ... }:
{
  home = {
    username = "test";
    homeDirectory = "/home/test";
    stateVersion = "26.05";
  };

  programs = {
    home-manager.enable = true;
    bash = {
      enable = true;
      shellAliases = {
        hello = "echo hello from the test user";
      };
    };
  };

  home.packages = [ pkgs.hello ];
}
