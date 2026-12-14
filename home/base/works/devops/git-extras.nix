{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.git-extras;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.git-extras.enable =
    lib.mkEnableOption "git extras (extras / stats / commit / security tools + diff-so-fancy)";

  config = lib.mkIf cfg.enable {
    home.packages =
      g.works.devops.git.extras
      ++ g.works.devops.git.stats
      ++ g.works.devops.git.commit
      ++ g.works.devops.git.security;

    programs.diff-so-fancy = {
      enable = true;
      enableGitIntegration = true;
    };
  };
}
