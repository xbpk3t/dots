{
  config,
  lib,
  ...
}:
let
  stylixOn = config.modules.desktop.stylix.enable or false;
  stylixThemeColors =
    colors: with colors; {
      text = {
        primary = base05;
        secondary = base07;
        inverted = base00;
        faint = base04;
        warning = base0A;
        success = base0B;
        error = base08;
        actor = base07;
      };
      background.selected = base02;
      border = {
        primary = base04;
        secondary = base03;
        faint = base02;
      };
      icon = {
        newcontributor = base0C;
        contributor = base0B;
        collaborator = base0A;
        member = base0D;
        owner = base0E;
        unknownrole = base04;
      };
    };
in
{
  config = lib.mkIf config.modules.works.devops.git.gh-extensions.enable {
    programs.gh-dash = {
      enable = true;
      package = null;
      settings = {
        prSections = [
          {
            title = "My Pull Requests";
            filters = "is:open author:@me";
          }
          {
            title = "Needs My Review";
            filters = "is:open review-requested:@me";
          }
          {
            title = "Involved";
            filters = "is:open involves:@me -author:@me";
          }
          {
            title = "Assigned";
            filters = "is:open assignee:@me";
          }
          {
            title = "Dots";
            filters = "is:open repo:xbpk3t/dots";
          }
        ];
        issuesSections = [
          {
            title = "My Issues";
            filters = "is:open author:@me";
          }
          {
            title = "Assigned";
            filters = "is:open assignee:@me";
          }
          {
            title = "Involved";
            filters = "is:open involves:@me -author:@me";
          }
          {
            title = "Recent";
            filters = "is:open updated:>={{ nowModify \"-2w\" }} sort:updated-desc";
          }
          {
            title = "Triage";
            filters = "is:open no:assignee sort:updated-desc";
          }
          {
            title = "Docs";
            filters = "is:open repo:xbpk3t/docs sort:updated-desc";
          }
        ];
        notificationsSections = [
          {
            title = "Unread";
            filters = "is:unread";
          }
          {
            title = "All";
            filters = "";
          }
          {
            title = "Created";
            filters = "reason:author";
          }
          {
            title = "Participating";
            filters = "reason:participating";
          }
          {
            title = "Mentioned";
            filters = "reason:mention";
          }
          {
            title = "Review Requested";
            filters = "reason:review-requested";
          }
          {
            title = "Assigned";
            filters = "reason:assign";
          }
          {
            title = "Subscribed";
            filters = "reason:subscribed";
          }
          {
            title = "Team Mentioned";
            filters = "reason:team-mention";
          }
        ];
        repo = {
          branchesRefetchIntervalSeconds = 30;
          prsRefetchIntervalSeconds = 60;
        };
        defaults = {
          preview = {
            open = true;
            width = 0.45;
            height = 0.6;
            position = "auto";
          };
          prsLimit = 20;
          prApproveComment = "LGTM";
          issuesLimit = 20;
          notificationsLimit = 20;
          view = "prs";
          layout = {
            prs = {
              updatedAt.width = 5;
              createdAt.width = 5;
              repo.width = 20;
              author.width = 15;
              authorIcon.hidden = false;
              labels = {
                width = 22;
                hidden = true;
              };
              assignees = {
                width = 20;
                hidden = true;
              };
              base = {
                width = 15;
                hidden = true;
              };
              lines.width = 15;
              linkedIssues.width = 3;
              conflicts.width = 3;
            };
            issues = {
              updatedAt.width = 5;
              createdAt.width = 5;
              repo.width = 15;
              creator.width = 10;
              creatorIcon.hidden = false;
              assignees = {
                width = 20;
                hidden = true;
              };
              comments.width = 5;
              reactions.width = 6;
              linkedPrs.width = 3;
            };
          };
          refetchIntervalMinutes = 30;
        };
        keybindings = {
          universal = [
            {
              key = "z";
              name = "open in lazygit";
              command = "cd {{.RepoPath}} && lazygit";
            }
          ];
          prs = [
            {
              key = "T";
              name = "worktree + lazygit";
              command = "cd {{.RepoPath}} && wt switch pr:{{.PrNumber}} -x lazygit";
            }
            # gh-dash 4.27 的 y/Y 走 atotto/clipboard，远程无 xclip 会报错；
            # TODO(gh-dash #559 / PR #786): oscClipboard 进 nixpkgs 后改用 native 配置并删除本块覆盖
            {
              key = "y";
              name = "copy PR number";
              command = "printf '%s' '{{.PrNumber}}' | gh-clip-copy";
            }
            {
              key = "Y";
              name = "copy PR URL";
              command = "printf '%s' 'https://github.com/{{.RepoName}}/pull/{{.PrNumber}}' | gh-clip-copy";
            }
          ]
          ++ lib.optionals (config.modules.works.devops.git.tuicr.enable or false) [
            {
              key = "I";
              name = "review in tuicr";
              command = "cd {{.RepoPath}} && tuicr pr {{.PrNumber}}";
            }
          ];
          issues = [
            {
              key = "N";
              name = "new issue";
              command = "gh issue create --repo {{.RepoName}}";
            }
            {
              key = "y";
              name = "copy issue number";
              command = "printf '%s' '{{.IssueNumber}}' | gh-clip-copy";
            }
            {
              key = "Y";
              name = "copy issue URL";
              command = "printf '%s' 'https://github.com/{{.RepoName}}/issues/{{.IssueNumber}}' | gh-clip-copy";
            }
          ];
        };
        repoPaths = {
          "xbpk3t/*" = "~/Desktop/*";
          "xbpk3t/amp-poc-sandbox" = "~/amp-poc/sandbox";
        };
        theme = {
          ui = {
            sectionsShowCount = true;
            table = {
              showSeparator = true;
              compact = false;
            };
          };
        }
        // lib.optionalAttrs stylixOn {
          colors = stylixThemeColors config.lib.stylix.colors.withHashtag;
        };
        # gh-dash 对精确值 "delta" 会补 --paging always
        pager.diff = "delta";
        confirmQuit = false;
        showAuthorIcons = true;
        smartFilteringAtLaunch = true;
        includeReadNotifications = true;
      };
    };
  };
}
