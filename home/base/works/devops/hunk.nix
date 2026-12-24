{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.hunk;
  tomlFormat = pkgs.formats.toml { };
in
{
  options.modules.devops.hunk = with lib; {
    enable = mkEnableOption "hunk review-first terminal diff viewer (nix package + config.toml)";
  };

  config = lib.mkIf cfg.enable {
    home.packages = with inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}; [
      hunk
    ];

    home.file.".config/hunk/config.toml" = {
      force = true;
      source = tomlFormat.generate "hunk-config.toml" {
        theme = "auto";
        mode = "auto";
        vcs = "git";
        watch = false;
        exclude_untracked = false;
        line_numbers = true;
        wrap_lines = false;
        menu_bar = true;
        agent_notes = false;
        transparent_background = false;
      };
    };
  };
}
