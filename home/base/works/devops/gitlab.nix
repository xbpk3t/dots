{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.gitlab;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.gitlab.enable = lib.mkEnableOption "GitLab CLI (glab) + aliases config";

  config = lib.mkIf cfg.enable {
    home.packages = g.works.devops.git.forge;

    xdg.configFile."glab-cli/aliases.yml".text = ''
      ci: pipeline ci
      pr: mr
    '';
  };
}
