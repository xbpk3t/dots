{
  config,
  globals,
  pkgs,
  userMeta,
  ...
}:
let
  inherit (userMeta) username;
in
{
  programs = {
    bash.enable = true;
  };

  services.userborn.enable = true;

  users = {
    mutableUsers = false;

    defaultUserShell = pkgs.zsh;

    groups = {
      "${username}" = { };
      dialout = { };
      plugdev = { };
    };

    users = {
      root = {
        hashedPasswordFile = config.sops.secrets.ME_PASS_HASH.path;
        shell = pkgs.zsh;
        openssh.authorizedKeys.keys = globals.auth.adminKeys;
      };

      "${username}" = {
        hashedPasswordFile = config.sops.secrets.ME_PASS_HASH.path;

        openssh.authorizedKeys.keys = globals.auth.adminKeys;

        extraGroups = [
          username
          "users"
          "nix-users"
          "input"
        ];
      };
    };
  };
}
