{
  lib,
  ...
}:
{
  modules.langs.yaml.cli.enable = lib.mkDefault true;

  programs.jq = {
    enable = true;

    colors = {
      null = "0;37";
      false = "0;37";
      true = "0;37";
      numbers = "0;37";
      strings = "0;32";
      arrays = "1;37";
      objects = "1;37";
      objectKeys = "1;34";
    };
  };

  programs.zsh.shellAliases = {
  };
}
