{ config, lib, ... }:
let
  cfg = config.modules.os.helix;
in
{
  options.modules.os.helix = {
    enable = lib.mkEnableOption "Helix editor (default editor)";

    clipboardProvider = lib.mkOption {
      type = lib.types.str;
      default = "termcode";
      description = "Helix clipboard provider; termcode uses OSC 52 for remote sessions.";
    };
  };

  config.programs.helix = lib.mkIf cfg.enable {
    enable = true;
    defaultEditor = true;

    settings = {
      theme = "monokai";

      editor = {
        true-color = true;
        color-modes = true;
        bufferline = "multiple";

        clipboard-provider = cfg.clipboardProvider;

        soft-wrap = {
          enable = true;
          wrap-at-text-width = true;
        };

        lsp = {
          display-messages = true;
          display-inlay-hints = true;
        };

        gutters = {
          layout = [
            "diff"
            "diagnostics"
            "line-numbers"
            "spacer"
          ];
        };

        indent-guides = {
          render = true;
          character = "╎";
          skip-levels = 1;
        };
        cursor-shape = {
          insert = "bar";
          normal = "block";
          select = "underline";
        };

        statusline = {
          left = [
            "mode"
            "spinner"
            "version-control"
          ];
          center = [
            "file-base-name"
            "file-modification-indicator"
          ];
          right = [
            "diagnostics"
            "position"
            "file-encoding"
            "file-type"
          ];
          separator = "│";

          mode = {
            normal = "NORMAL";
            insert = "INSERT";
            select = "SELECT";
          };
        };

        whitespace = {
          render.tab = "all";
          characters = {
            tab = "→";
            newline = "¶";
            space = "·";
          };
        };

        idle-timeout = 0;
        completion-trigger-len = 1;
        line-number = "relative";
        scrolloff = 99999;
        file-picker.hidden = false;
        file-picker.ignore = false;

        end-of-line-diagnostics = "hint";
        inline-diagnostics.cursor-line = "warning";

        auto-save = {
          focus-lost = true;

          after-delay = {
            enable = true;
            timeout = 3000;
          };
        };

        cursorline = true;
        rulers = [ 80 ];
        default-line-ending = "lf";
        auto-info = true;
      };
      keys = {
        normal = {
          space = {
            w = ":w";
            q = ":quit!";
            Q = ":write-quit-all";
            f = ":buffer-close!";
            A-f = ":toggle auto-format";
            "." = ":toggle file-picker.git-ignore";
          };

          "Y" = ":clipboard-yank";

          "b" = ":buffer-close";

          left = "goto_previous_buffer";
          right = "goto_next_buffer";

          g = {
            j = "goto_file_end";
            k = "goto_file_start";
          };

          "G" = "goto_last_line";

          "#" = "toggle_comments";
          c = "change_selection_noyank";
          d = "delete_selection_noyank";
          A-d = "delete_selection";

          tab = "move_parent_node_end";
          S-tab = "move_parent_node_start";

          N = "extend_search_next";
          A-n = "search_prev";
          A-N = "extend_search_prev";

          C-d = [
            "page_cursor_half_down"
            "align_view_center"
          ];
          C-u = [
            "page_cursor_half_up"
            "align_view_center"
          ];
          C-j = [
            "extend_to_line_bounds"
            "delete_selection"
            "paste_after"
          ];
          C-k = [
            "extend_to_line_bounds"
            "delete_selection"
            "move_line_up"
            "paste_before"
          ];
        };
        select = {
          "Y" = ":clipboard-yank";
          tab = "extend_parent_node_end";
          S-tab = "extend_parent_node_start";
        };
        insert = {
          j = {
            j = "normal_mode";
          };
          "A-h" = "move_char_left";
          "A-j" = "move_line_down";
          "A-k" = "move_line_up";
          "A-l" = "move_char_right";

          C-w = [
            "move_prev_word_start"
            "delete_selection_noyank"
          ];
          C-u = [
            "extend_to_line_bounds"
            "delete_selection_noyank"
            "open_above"
          ];
          C-space = "completion";
          S-tab = "move_parent_node_start";
        };
      };
    };

    languages = {
      language-server = {
        typescript-ls = {
          command = "tsc";
          args = [
            "--lsp"
            "--stdio"
          ];
        };
      };

      language = [
        {
          name = "typescript";
          language-servers = [ "typescript-ls" ];
        }
        {
          name = "tsx";
          language-servers = [ "typescript-ls" ];
        }
        {
          name = "rust";
          auto-format = true;
        }
        {
          name = "nix";
          formatter = {
            command = "nixfmt";
          };
          auto-format = true;
        }
        {
          name = "go";
          formatter = {
            command = "gofmt";
          };
          auto-format = true;
        }
        {
          name = "markdown";
          formatter = {
            command = "hongdown";
            args = [
              "--line-width=120"
              "--stdin"
            ];
          };
          auto-format = true;
        }
        {
          name = "yaml";
          formatter = {
            command = "prettier";
            args = [
              "--stdin-filepath"
              "%{buffer_name}"
            ];
          };
          auto-format = true;
        }
        {
          name = "json";
          auto-format = true;
        }
        {
          name = "jsonc";
          file-types = [
            "jsonc"
            "hujson"
          ];
          auto-format = true;
        }
        {
          name = "toml";
          auto-format = true;
        }
        {
          name = "sql";
          formatter = {
            command = "sql-formatter";
            args = [
              "-l"
              "postgresql"
              "-c"
              "{\"keywordCase\": \"lower\", \"dataTypeCase\": \"lower\", \"functionCase\": \"lower\", \"expressionWidth\": 120, \"tabWidth\": 4}"
            ];
          };
          auto-format = true;
        }
      ];
    };
  };
}
