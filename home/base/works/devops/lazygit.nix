{
  config,
  editorMeta,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.devops.git.tui;
in
{
  config = lib.mkIf cfg.enable {

    home = {
      shellAliases = {
        lzg = "lazygit";
      };
    };

    programs.delta = {
      enable = true;
      enableGitIntegration = true;
    };

    programs.lazygit = {
      enable = true;
      package = pkgs.lazygit;
      settings = {
        git = {
          diffRenderers = [
            {
              colorArg = "always";

              command = "delta -s --paging=never --line-numbers --{{colorScheme}}";
            }
          ];
          disableForcePushing = true;
        };
        gui = {
          language = "en";
          mouseEvents = false;
          sidePanelWidth = 0.2;
          mainPanelSplitMode = "flexible";
          showFileTree = false;
          nerdFontsVersion = "3";
          commitHashLength = 6;
          showDivergenceFromBaseBranch = "arrowAndNumber";
        };
        quitOnTopLevelReturn = true;
        disableStartupPopups = true;
        promptToReturnFromSubprocess = false;
        os = {
          editPreset = editorMeta.lazygitPreset;
        };
        keybinding = {
          files = {
            stashAllChanges = "<c-a>";
          };
          commits = {
            resetCherryPick = "<c-x>";
          };
          universal = {
            prevItem = [
              "e"
              "<up>"
            ];
            nextItem = [
              "n"
              "<down>"
            ];
            scrollUpMain = "<up>";
            scrollDownMain = "<down>";
            nextMatch = "j";
            prevMatch = "J";
            new = "<c-a>";
            edit = "<c-r>";
          };
        };
        customCommands = [
          {
            key = "C";
            context = "files";
            command = "wt step commit";
            output = "terminal";
            loadingText = "Launching wt commit wizard...";
            description = "Run wt step commit for staged changes";
          }
          {
            key = "U";
            context = "global";
            command = "ugit";
            description = "undo git operations with ugit";
            output = "terminal";
          }
        ]
        ++ lib.optionals (config.modules.works.devops.git.tuicr.enable or false) [
          {
            key = "I";
            context = "files";
            command = "tuicr -w -p {{.SelectedFile.Name | quote}}";
            description = "review selected file's changes in tuicr";
            output = "terminal";
          }
          {
            key = "I";
            context = "commits, subCommits";
            command = "tuicr -r {{.SelectedCommitRange.From}}^..{{.SelectedCommitRange.To}}";
            description = "review selected commits in tuicr";
            output = "terminal";
          }
        ];
      };
    };
  };
}
