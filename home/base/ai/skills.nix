{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.modules.AI.skills;
in
{
  imports = [
    inputs.agent-skills.homeManagerModules.default
  ];

  config = lib.mkIf cfg.enable {
    programs.agent-skills = {
      enable = true;
      sources = {
        local = {
          path = ./skills;
        };
      };
      skills = {
        enableAll = true;
      };
    };

    home.file.".apm/apm.yml" = {
      source = ./apm.yml;
      force = true;
    };
  };
}
