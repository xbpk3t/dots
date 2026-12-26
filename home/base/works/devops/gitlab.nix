{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.works.devops.git.glab;
in
{
  config = lib.mkIf cfg.enable {

    xdg.configFile."glab-cli/aliases.yml".text = ''
      ci: pipeline ci
      pr: mr
    '';
  };
}
