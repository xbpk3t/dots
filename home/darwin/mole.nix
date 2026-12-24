{ pkgs, ... }:
{
  home = {
    packages = [ pkgs.mole-cleaner ];

    file.".config/mole/whitelist".text = ''
      ~/.cache/pre-commit
      ~/.cache/prek
    '';

    shellAliases = {
      "moc" = "mo clean --dry-run --debug";
      "mop" = "mo purge --dry-run";
      "mos" = "mo status";
    };
  };
}
