{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.modules.desktop.zed;
  lspPackages = config.modules.langs.lsp.packages;
  # excludeLanguageServer = name: "!${name}";
  fontFeatures = {
    calt = false;
    liga = false;
    clig = false;
    dlig = false;
    hlig = false;
    rlig = false;
  };

  enabledExts = [
    "nix"
    "rst"
    "basher"
    "catppuccin-icons"
    "git-firefly"
    "markdown-oxide"
    # "snippets"
    "toml"
    # "typos"
    "zig"
    # "golangci-lint"
    "just"
    "nu"
    "scss"
    "svelte"
    "lua"
    # "tsgo"
    "ini"
    "astro"
    "docker-compose"
    "html"
    "vue"
    "dockerfile"
    "make"
    "sql"
    "terraform"
    "comment"
    "log"
    "mermaid"
    "plantuml"
  ];
  disabledExts = [
    "biome"
    "marksman"
    "oxc"
  ];
  exts = lib.genAttrs enabledExts (_: true) // lib.genAttrs disabledExts (_: false);
  autoUpdateExts = lib.genAttrs enabledExts (_: true);

  settings = {
    theme = "Monokai-Z";

    icon_theme = "Catppuccin Mocha";

    base_keymap = "JetBrains";

    auto_update = false;

    vim_mode = false;

    autosave = {
      after_delay = {
        milliseconds = 500;
      };
    };

    redact_private_values = true;

    file_types = {
      Dockerfile = [
        "Dockerfile"
        "Dockerfile.*"
      ];
      JSON = [
        "json"
        "jsonc"
        "*.code-snippets"
      ];
      "Ini" = [
        ".env"
        ".env.*"
        "*.env"
      ];
    };

    ui_font_size = 14;
    ui_font_family = ".ZedSans";

    buffer_font_size = 13;
    buffer_font_weight = 100;

    tab_size = 2;
    preferred_line_length = 120;
    soft_wrap = "editor_width";
    buffer_font_family = ".ZedMono";
    ui_font_weight = 100;
    buffer_line_height = "standard";
    agent_buffer_font_size = 13;

    markdown_preview_font_size = 13;

    telemetry = {
      diagnostics = false;
      metrics = false;
    };

    scrollbar = {
      show = "system";
    };

    status_bar = {
      show_active_file = true;
    };

    search = {
      whole_word = false;
      case_sensitive = false;
      include_ignored = false;
      regex = false;
      button = true;
      center_on_match = true;
    };

    search_wrap = true;

    seed_search_query_from_cursor = "always";
    use_smartcase_search = true;

    file_scan_exclusions = [
      "**/.git"
      "**/.svn"
      "**/.hg"
      "**/.sl"
      "**/.repo"
      "**/CVS"
      "**/.DS_Store"
      "**/Thumbs.db"
      "**/.classpath"
      "**/.settings"

      "**/node_modules"
      "**/dist"
      "**/.idea"

      "**/out"
      "**/.husky"
      "**/.turbo"
      "**/.vscode-test"
      "**/.vscode"
      "**/.next"
      "**/.storybook"
      "**/.tap"
      "**/.nyc_output"
      "**/report"
    ];

    file_scan_inclusions = [
      ".env*"
      "**/*.local.json"
    ];

    buffer_font_features = fontFeatures;
    ui_font_features = fontFeatures;

    terminal = {
      alternate_scroll = "off";
      blinking = "terminal_controlled";
      copy_on_select = false;
      keep_selection_on_copy = true;
      dock = "right";
      default_width = 640;
      default_height = 320;
      detect_venv = {
        on = {
          directories = [
            ".env"
            "env"
            ".venv"
            "venv"
          ];
          activate_script = "default";
        };
      };
      env = {
      };
      font_family = ".ZedMono";
      font_features = fontFeatures;
      font_size = 13;

      line_height = "standard";
      minimum_contrast = 45;
      option_as_meta = false;
      button = true;
      shell = "system";
      toolbar = {
        breadcrumbs = false;
      };
      working_directory = "current_project_directory";

      scrollbar = {
        show = "system";
      };
    };

    toolbar = {
      breadcrumbs = false;
      quick_actions = false;
      selections_menu = false;
      agent_review = false;
      code_actions = false;
    };

    tab_bar = {
      show = false;
      show_nav_history_buttons = false;
      show_tab_bar_buttons = false;
    };

    preview_tabs = {
      enable_keep_preview_on_code_navigation = true;
      enable_preview_multibuffer_from_code_navigation = true;
      enable_preview_from_file_finder = true;
    };

    use_system_window_tabs = false;

    indent_guides = {
      enabled = true;
      line_width = 1;
      active_line_width = 1;

      coloring = "indent_aware";
      background_coloring = "disabled";
    };

    close_on_file_delete = true;

    project_panel = {
      button = true;
      default_width = 240;
      dock = "left";
      entry_spacing = "standard";
      file_icons = true;
      folder_icons = true;
      git_status = true;
      indent_size = 20;
      auto_reveal_entries = false;
      auto_fold_dirs = true;
      drag_and_drop = true;
      scrollbar = {
        show = "system";
      };
      sticky_scroll = true;
      show_diagnostics = "all";
      indent_guides = {
        show = "always";
      };
      hide_root = false;
      starts_open = true;
    };
    collaboration_panel = {
      button = false;
      dock = "left";
    };

    outline_panel = {
      button = true;
      default_width = 300;
      dock = "right";
      file_icons = true;
      folder_icons = true;
      git_status = true;
      indent_size = 20;
      auto_reveal_entries = true;
      auto_fold_dirs = true;
      indent_guides = {
        show = "always";
      };
      scrollbar = {
        show = null;
      };
    };

    git_panel = {
      button = true;
      dock = "left";

      tree_view = true;
      default_width = 360;
      status_style = "icon";
      fallback_branch_name = "main";
      sort_by_path = true;
      collapse_untracked_diff = true;
      scrollbar = {
        show = null;
      };
    };

    debugger = {
      dock = "bottom";
    };

    restore_on_startup = "last_session";
    disable_ai = true;
    cursor_shape = "bar";

    bottom_dock_layout = "contained";

    gutter = {
      line_numbers = true;
      runnables = true;
      breakpoints = true;
      folds = true;
      min_line_number_digits = 0;
    };

    git = {
      git_gutter = "hide";
      inline_blame = {
        enabled = true;
        location = "status_bar";
      };
      branch_picker = {
        show_author_name = true;
      };
      hunk_style = "staged_hollow";

      diff_view_style = "split";
    };

    file_finder = {
    };

    relative_line_numbers = "disabled";

    scroll_beyond_last_line = "vertical_scroll_margin";

    ssh_connections = [
      {
        host = "nixos-vps-agt";
        args = [
        ];
        projects = [
          {
            paths = [ "/home/luck/Desktop/docs-alfred" ];
          }
        ];
        nickname = "agt";
      }
    ];

    auto_install_extensions = exts;
    auto_update_extensions = autoUpdateExts;

    inlay_hints = {
      enabled = true;
    };

    languages = {
      Markdown = {
        document_symbols = "on";
      };

      Nix = {
        # language_servers = [
        #   "nil"
        # ];
        enable_language_server = false;
        format_on_save = "on";
        formatter = {
          external = {
            command = "nixfmt";
            arguments = [
              "--quiet"
            ];
          };
        };
      };

      YAML = {
        format_on_save = "off";
        use_on_type_format = false;
        tab_size = 2;
        # language_servers = [
        #   "yaml-language-server"
        #   (excludeLanguageServer "docker-compose")
        # ];
        # formatter = "language_server";
        enable_language_server = false;
      };

      JSON = {
        enable_language_server = false;
        format_on_save = "on";
        use_on_type_format = true;
        formatter = {
          external = {
            command = "prettier";
            arguments = [
              "--stdin-filepath"
              "{buffer_path}"
              "--trailing-comma"
              "none"
            ];
          };
        };
      };

      JSONC = {
        enable_language_server = false;
        format_on_save = "on";
        use_on_type_format = true;
        formatter = {
          external = {
            command = "prettier";
            arguments = [
              "--stdin-filepath"
              "{buffer_path}"
              "--trailing-comma"
              "none"
            ];
          };
        };
      };

      Go = {
        # language_servers = [
        #   "..."
        #
        #   "gopls"
        #
        #   "golangci-lint"
        # ];
        enable_language_server = false;
      };

      Python = {
        tab_size = 4;
        format_on_save = "off";
        # formatter = {
        #   language_server = {
        #     name = "ruff";
        #   };
        # };
        enable_language_server = false;

        # language_servers = [
        #   "pyright"
        #   "ruff"
        # ];
      };

      JavaScript = {
        formatter = {
          external = {
            command = "prettier";
            arguments = [
              "--stdin-filepath"
              "{buffer_path}"
            ];
          };
        };
        format_on_save = "on";
        tab_size = 2;
      };

      TypeScript = {
        document_symbols = "on";
        format_on_save = "on";
        inlay_hints = {
          enabled = true;
          show_parameter_hints = false;
          show_other_hints = true;
          show_type_hints = true;
        };
        # language_servers = [
        #   "typescript-ls"
        #   "!vtsls"
        #   "!typescript-language-server"
        #   "..."
        # ];
        enable_language_server = false;
      };

      TSX = {
        # language_servers = [
        #   "typescript-ls"
        #   "!vtsls"
        #   "!typescript-language-server"
        #   "..."
        # ];
        enable_language_server = false;
      };
    };

    lsp = {
      #       nil = {
      #         settings = {
      #           nix = {
      #             flake = {
      #               autoArchive = true;
      #               autoEvalInputs = false;
      #             };
      #           };
      #         };
      #       };

      #       typescript-ls = {
      #         settings = {
      #           package_version = "7.0.2";
      #         };
      #       };

      #       yaml-language-server = {
      #         settings = {
      #           yaml = {
      #             format = {
      #               enable = true;
      #               printWidth = 3000;
      #               bracketSpacing = false;
      #             };
      #             schemas = {
      #               "https://raw.githubusercontent.com/xbpk3t/docs-alfred/refs/heads/main/cmd/skx/schema/prpt.schema.json" =
      #                 [
      #                   "**/zzz/references/**/*.yml"
      #                   "**/.worktrees/**/zzz/references/**/*.yml"
      #                 ];
      #               "https://raw.githubusercontent.com/xbpk3t/docs-alfred/refs/heads/main/internal/gh/schema/gh.schema.json" =
      #                 [
      #                   "**/data/gh/**/*.yml"
      #                 ];
      #               "https://raw.githubusercontent.com/xbpk3t/docs-alfred/refs/heads/main/internal/gh/schema/goods.schema.json" =
      #                 [
      #                   "**/data/goods/**/*.yml"
      #                   "**/data/goods/**/.*.yml"
      #                 ];
      #               "https://raw.githubusercontent.com/xbpk3t/docs-alfred/refs/heads/main/internal/gh/schema/books.schema.json" =
      #                 [
      #                   "**/data/books/**/*.yml"
      #                   "**/data/ntl/**/*.yml"
      #                 ];
      #             };
      #             schemaStore.enable = false;
      #           };
      #         };
      #       };

      #       tailwindcss-language-server = {
      #         settings = {
      #           classAttributes = [
      #             "class"
      #             "className"
      #             "ngClass"
      #             "styles"
      #           ];
      #         };
      #       };
    };
  };

  paneBindings = prefix: {
    "${prefix}h" = "workspace::ActivatePaneLeft";
    "${prefix}l" = "workspace::ActivatePaneRight";
    "${prefix}k" = "workspace::ActivatePaneUp";
    "${prefix}j" = "workspace::ActivatePaneDown";
  };
  editorKeymap = {
    context = "Editor";
    bindings = paneBindings "ctrl-";
  };
  projectPanelKeymap = {
    context = "ProjectPanel && not_editing";
    bindings = {
      a = "project_panel::NewFile";
      A = "project_panel::NewDirectory";
      r = "project_panel::Rename";
      d = [
        "project_panel::Trash"
        { skip_prompt = false; }
      ];
      x = "project_panel::Cut";
      c = "project_panel::Copy";
      p = "project_panel::Paste";
    }
    // paneBindings "ctrl-";
  };
  dockKeymap = {
    context = "Dock";
    bindings = paneBindings "ctrl-w ";
  };
  workspaceKeymap = {
    context = "Workspace";
    bindings = {
      "cmd-b" = null;
    };
  };
  paneToggleKeymap = {
    bindings = {
      "ctrl-1" = "project_panel::ToggleFocus";
      "ctrl-7" = "outline_panel::ToggleFocus";
      "ctrl-8" = "terminal_panel::Toggle";
      "ctrl-9" = "git_panel::ToggleFocus";
    };
  };
  textFinderKeymap = {
    bindings = {
      "cmd-shift-f" = "text_finder::Toggle";
    };
  };
  fontSizeKeymap = {
    bindings = {
      "cmd-=" = null;
      "cmd-+" = null;
      "cmd--" = null;
      "cmd-0" = null;
    };
  };

  keymaps = [
    editorKeymap
    projectPanelKeymap
    dockKeymap
    workspaceKeymap
    paneToggleKeymap
    textFinderKeymap
    fontSizeKeymap
  ];

  tasks = [
    {
      "label" = "List TODO/FIXME";
      "command" = "rg";
      "args" = [
        "--vimgrep"
        "--hyperlink-format=file://{path}:{line}:{column}"
        "-e FIXME:"
        "-e TODO:"
        "-e MAYBE:"
        "."
      ];
      "cwd" = "\${ZED_WORKTREE_ROOT}";
      "use_new_terminal" = true;
      "allow_concurrent_runs" = false;
      "reveal" = "always";
      "hide" = "never";
      "show_summary" = true;
      "show_command" = true;
      "reveal_target" = "center";
    }
  ];

  monokaiTheme = {
    "$schema" = "https://zed.dev/schema/themes/v0.2.0.json";

    name = "Monokai";
    author = "lucas";
    themes = [
      {
        name = "Monokai-Z";
        appearance = "dark";
        style = {
          background = "#272822";
          "background.appearance" = "opaque";
          border = "#131310";
          "border.disabled" = "#161613";
          "border.focused" = "#6e7066";
          "border.selected" = "#161613";
          "border.transparent" = "#161613";
          "border.variant" = "#131310";
          conflict = "#fd971f";
          created = "#a6e22e";
          deleted = "#f92672";
          "drop_target.background" = "#161613bf";
          "editor.active_line.background" = "#3e3d32";
          "editor.active_line_number" = "#fdfff1";
          "editor.active_wrap_guide" = "#464741";
          "editor.background" = "#272822";
          "editor.document_highlight.read_background" = "#3c3c57";
          "editor.document_highlight.write_background" = "#472c47";
          "editor.document_highlight.bracket_background" = "#3a6da0";
          "editor.foreground" = "#f8f8f2";
          "editor.gutter.background" = "#272822";
          "editor.line_number" = "#f8f8f2";
          "editor.subheader.background" = "#20211c";
          "editor.wrap_guide" = "#464741";
          "editor.indent_guide" = "#464741";
          "editor.indent_guide_active" = "#464741";
          "editor.invisible" = "#464741";
          "element.background" = "#3b3c35";
          "element.hover" = "#20211c";
          "element.selected" = "#fdfff10c";
          "elevated_surface.background" = "#20211c";
          error = "#f92672";
          "error.background" = "#20211c";
          "error.border" = "#131310";
          "ghost_element.hover" = "#fdfff10c";
          "ghost_element.selected" = "#fdfff10c";
          hidden = "#919288";
          hint = "#919288";
          "hint.background" = "#20211c";
          "hint.border" = "#131310";
          ignored = "#57584f";
          info = "#e6db74";
          "info.background" = "#20211c";
          "info.border" = "#131310";
          "link_text.hover" = "#fdfff1";
          modified = "#fd971f";
          "pane_group.border" = "#131310";
          "panel.background" = "#20211c";
          "panel.focused_border" = "#ffffff20";
          players = [
            {
              background = "#fdfff1";
              cursor = "#fdfff1";
              selection = "#fdfff11a";
            }
            {
              background = "#f92672";
              cursor = "#f92672";
              selection = "#f926721a";
            }
            {
              background = "#a6e22e";
              cursor = "#a6e22e";
              selection = "#a6e22e1a";
            }
            {
              background = "#fd971f";
              cursor = "#fd971f";
              selection = "#fd971f1a";
            }
            {
              background = "#e6db74";
              cursor = "#e6db74";
              selection = "#e6db741a";
            }
            {
              background = "#ae81ff";
              cursor = "#ae81ff";
              selection = "#ae81ff1a";
            }
            {
              background = "#66d9ef";
              cursor = "#66d9ef";
              selection = "#66d9ef1a";
            }
          ];
          predictive = "#919288";
          "scrollbar.thumb.active_background" = "#fdfff159";
          "scrollbar.thumb.background" = "#c0c1b526";
          "scrollbar.thumb.border" = "#c0c1b526";
          "scrollbar.thumb.hover_background" = "#fdfff126";
          "scrollbar.track.background" = "#272822";
          "scrollbar.track.border" = "#272822";

          "search.match_background" = "#ffcc00";

          "status_bar.background" = "#20211c";
          "surface.background" = "#3b3c35";
          syntax = {
            attribute = {
              color = "#66d9ef";
              font_style = "italic";
            };
            boolean = {
              color = "#ae81ff";
            };

            comment = {
              color = "#75715E";
              font_style = "italic";
            };

            "comment.doc" = {
              color = "#75715E";
              font_style = "italic";
            };
            constant = {
              color = "#ae81ff";
            };
            constructor = {
              color = "#f92672";
            };
            emphasis = {
              font_style = "italic";
            };
            "emphasis.strong" = {
              font_weight = 700;
            };
            function = {
              color = "#a6e22e";
            };
            keyword = {
              color = "#f92672";
            };
            label = {
              color = "#a6e22e";
            };
            link_text = {
              color = "#c7c7ff";
            };
            link_uri = {
              color = "#a6e22e";
            };
            number = {
              color = "#ae81ff";
            };
            operator = {
              color = "#f92672";
            };
            preproc = {
              color = "#ae81ff";
            };
            property = {
              color = "#f92672";
            };
            punctuation = {
              color = "#f92672";
            };
            "punctuation.bracket" = {
              color = "#f8f8f2";
            };
            "punctuation.delimiter" = {
              color = "#f8f8f2";
            };
            "punctuation.list_marker" = {
              color = "#f92672";
            };
            "punctuation.special" = {
              color = "#f8f8f2";
            };
            string = {
              color = "#e6db74";
            };
            "string.escape" = {
              color = "#ae81ff";
            };
            "string.regex" = {
              color = "#e6db74";
            };
            "string.special" = {
              color = "#fd971f";
            };
            "string.special.symbol" = {
              color = "#fd971f";
            };
            tag = {
              color = "#f92672";
            };

            title = {
              color = "#f92672";
            };
            "text.literal" = {
              color = "#e6db74";
            };

            type = {
              color = "#a6e22e";
            };
            variable = {
              color = "#fdfff1";
            };
            "variable.special" = {
              color = "#ae81ff";
            };
          };
          "tab.active_background" = "#272822";
          "tab.inactive_background" = "#20211c";
          "tab_bar.background" = "#20211c";
          "terminal.ansi.black" = "#272822";
          "terminal.ansi.blue" = "#c7c7ff";
          "terminal.ansi.bright_black" = "#a7a7a7";
          "terminal.ansi.bright_blue" = "#c7c7ff";
          "terminal.ansi.bright_cyan" = "#66d9ef";
          "terminal.ansi.bright_green" = "#68e868";
          "terminal.ansi.bright_magenta" = "#ff2eff";
          "terminal.ansi.bright_red" = "#ff6767";
          "terminal.ansi.bright_white" = "#ffffff";
          "terminal.ansi.bright_yellow" = "#754200";
          "terminal.ansi.cyan" = "#66d9ef";
          "terminal.ansi.green" = "#68e868";
          "terminal.ansi.magenta" = "#ff2eff";
          "terminal.ansi.red" = "#ff6767";
          "terminal.ansi.white" = "#ffffff";
          "terminal.ansi.yellow" = "#754200";
          "terminal.background" = "#272822";
          text = "#fdfff1";
          "text.accent" = "#e6db74";
          "text.muted" = "#919288";
          "title_bar.background" = "#161713";
          "toolbar.background" = "#272822";
          "vim.insert.background" = "#a6e22e";
          "vim.mode.text" = "#272822";
          "vim.normal.background" = "#e6db74";
          "vim.visual.background" = "#fd971f";
          warning = "#fd971f";
          "warning.background" = "#20211c";
          "warning.border" = "#131310";
        };
      }
    ];
  };
in
{
  options.modules.desktop.zed = {
    enable = lib.mkEnableOption "Enable zed (client)";
    remote.enable = lib.mkEnableOption "Enable zed remote server (headless)";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {

      programs.zed-editor = {
        enable = pkgs.stdenv.hostPlatform.isLinux;
        package = lib.mkIf pkgs.stdenv.hostPlatform.isLinux pkgs.zed-editor;

        extraPackages = lspPackages;
      };

      home.file = {
        ".config/zed/settings.json" = {
          text = builtins.toJSON settings;
          force = true;
        };
        ".config/zed/keymap.json" = {
          text = builtins.toJSON keymaps;
          force = true;
        };
        ".config/zed/tasks.json" = {
          text = builtins.toJSON tasks;
          force = true;
        };
        ".config/zed/themes/monokai.json" = {
          text = builtins.toJSON monokaiTheme;
          force = true;
        };
      };
    })

    (lib.mkIf cfg.remote.enable {
      home.packages = lspPackages;

    })
  ];
}
