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

    # delta 是 diff-so-fancy 的超集（语法高亮、行内差异、并排），
    # 同时接管 git blame/diff/log/show 的 pager 与交互式 staging 的 diff filter。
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

              # side-by-side viewer
              # --paging=never 是必需的，确保 delta 不自行分页（lazygit 会处理）
              # colorScheme 由 lazygit 按终端背景传入 dark/light
              # 未加 --hyperlinks：必须 mouseEvents=true 才能点击跳转
              command = "delta -s --paging=never --line-numbers --{{colorScheme}}";
            }
          ];
          disableForcePushing = true;
        };
        gui = {
          language = "en";
          mouseEvents = false;
          sidePanelWidth = 0.2;
          mainPanelSplitMode = "flexible"; # one of "horizontal" | "flexible" | "vertical"
          showFileTree = false; # ` to toggle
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
            stashAllChanges = "<c-a>"; # instead of just 's' which I typod for 'c'
          };
          commits = {
            # 默认 <c-r> 与 universal.edit 冲突，且 initial binding 优先级更高
            resetCherryPick = "<c-x>";
          };
          universal = {
            # 保留方向键翻列表；e/n 与默认 k/j（legacy alt 合并）并存
            prevItem = [
              "e"
              "<up>"
            ];
            nextItem = [
              "n"
              "<down>"
            ];
            scrollUpMain = "<up>"; # main panel scroll up
            scrollDownMain = "<down>"; # main panel scroll down
            nextMatch = "j";
            prevMatch = "J";
            new = "<c-a>";
            edit = "<c-r>";
          };
        };
        customCommands = [
          # 新增：绑定 wt step commit 到 files 面板
          {
            # 有意覆盖内建 C（Commit changes using git editor）；c/w 仍保留原生提交
            key = "C";
            context = "files";
            command = "wt step commit";
            output = "terminal"; # 必须为 terminal 以便进入 wt 的交互式命令行
            loadingText = "Launching wt commit wizard...";
            description = "Run wt step commit for staged changes";
          }
          # 内建 z/Z 只覆盖 reflog 的 checkout/commit/rebase；ugit 可撤销
          # branch 删除、stash drop、merge、cherry-pick、push 等
          {
            key = "U";
            context = "global";
            command = "ugit";
            description = "undo git operations with ugit";
            output = "terminal";
          }
          # tuicr 用 I：R 在内建里是 Reword with editor，自定义绑定会覆盖它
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
