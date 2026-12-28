{
  lib,
  pkgs,
  editorMeta,
  ...
}:
{
  programs = {
    nushell = {
      enable = true;
      loadSessionVariables = false;

      environmentVariables = {
        EDITOR = editorMeta.command;
        VISUAL = editorMeta.command;
      };

      settings = {
        show_banner = false;

        history = {
          file_size = 1 * 1024 * 1024;
          max_size = 100000;
          sync_on_enter = true;
          file_format = "sqlite";
        };

        completions = {
          external = {
            enable = true;
            max_results = 100;
            completer = {
              case_sensitive = false;
            };
          };
        };

        error_style = "fancy";
        display_errors = {
          exit_code = true;
        };

        table = {
          mode = "rounded";
          index_mode = "always";
          trim = {
            methodology = "truncating";
            max_length = 80;
          };
        };

        filesize = {
          metric = true;
          format = "auto";
        };

        hooks = {
          pre_execution = "";
          pre_prompt = "";
        };
      };

      plugins = with pkgs.nushellPlugins; [
        formats
      ];
    };
  };

  modules.langs.nushell.lint.enable = lib.mkDefault true;
}
