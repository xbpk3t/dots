{ lib, ... }:
{
  programs = {
    starship = {
      enable = true;

      enableZshIntegration = true;

      settings = {
        "$schema" = "https://starship.rs/config-schema.json";

        format = lib.concatStrings [
          "$all"
          "$character"
        ];

        right_format = lib.concatStrings [
          "$cmd_duration"
        ];

        add_newline = true;

        character = {
          success_symbol = "[➜](bold green)";
          error_symbol = "[➜](bold red)";
        };

        time = {
          disabled = true;
          format = " [$time]($style)";
          time_format = "%T";
          style = "bright-cyan";
        };

        package = {
          disabled = true;
        };

        directory = {
          truncation_length = 0;
          truncate_to_repo = false;
          style = "bold #82AAFF";
        };

        git_branch = {
          format = "[$symbol$branch(:$remote_branch)]($style) ";
        };

        git_status = {
          style = "bold #82AAFF";
        };

        cmd_duration = {
          format = "[$duration]($style) ";
          min_time = 0;
          style = "bright-yellow";
        };

        hostname = {
          disabled = true;
        };

        username = {
          disabled = true;
        };

        os = {
          disabled = true;
        };
      };
    };
  };
}
