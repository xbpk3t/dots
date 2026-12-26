{
  config,
  pkgs,
  lib,
  stateVersion,
  ...
}:
{
  imports = [ ../../pkgs.nix ];

  home = {
    homeDirectory = lib.mkForce (
      if config.home.username == "root" then
        "/root"
      else if pkgs.stdenv.hostPlatform.isDarwin then
        "/Users/${config.home.username}"
      else
        "/home/${config.home.username}"
    );
    stateVersion = lib.mkDefault stateVersion;
  };

  programs.home-manager.enable = true;
}
