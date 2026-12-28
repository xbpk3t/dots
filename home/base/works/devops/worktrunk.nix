{
  config,
  globals,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.devops.git.worktree;
  tomlFormat = pkgs.formats.toml { };

  wtprScript = pkgs.writeShellApplication {
    name = "wtpr";
    runtimeInputs = [
      pkgs.git
      pkgs.gh
    ];
    text = ''
      test -f "$(git rev-parse --show-toplevel 2>/dev/null)/.git" || {
        echo "Error: not a linked worktree" >&2
        exit 1
      }
      if [ -n "$(git status --porcelain)" ]; then
        echo "Error: working tree not clean" >&2
        git status --short
        exit 1
      fi
      git push -u origin HEAD
      gh pr create --title "$(git branch --show-current)" --body ""
    '';
  };
in
{
  config = lib.mkIf cfg.enable {

    xdg.configFile."worktrunk/config.toml".source = tomlFormat.generate "worktrunk-config.toml" {
      worktree-path = "{{ repo_path }}/.worktrees/{{ branch | sanitize }}";

      post-switch = "apm compile --clean";

      post-merge = "apm compile --clean";

      commit = {
        stage = "none";

        generation = {
          command = "CLAUDECODE= MAX_THINKING_TOKENS=2048 claude -p --no-session-persistence --model ${globals.models.dsf} --tools '' --disable-slash-commands --setting-sources '' --system-prompt ''";

          template-append = ''

            风格要求：
            - conventional commits：type 用英文（feat/fix/refactor/docs/chore/ci/test…），
              按本次改动意图与 type 原意判断，不照抄 recent commits；可选 scope
            - subject 一行，尽量 ≤ 50 字符，硬上限 72；不加句号；用祈使/直接陈述（移除… / 修复…），不要「已移除」「本次修复」
            - 中文叙述 + 英文技术术语混排；已有英文术语不要硬译成中文
              原则：工具名、项目名、路径、配置键、常见基础设施概念保持英文
              例：input、module、flake、lock、host、topology、package、config、service、
              hook、worktree、branch、PR、API；nixos-generators、lib/nixos.nix、all-formats
            - 避免「输入与模块」「主机配置」这类生硬全中文；写成「input 与 module」「host 配置」
            - subject 与 body 之间空一行
            - body 仅在有必要时写：不要复述 diff
              需要时参考以下 template：
              ## 1) what：高层说明改了什么（不是逐文件罗列）
              ## 2) why：动机 / 背景
              ## 3) effect：影响范围或迁移注意（没有就省略）
            - Linear ID（如 ENG-123）写入 subject 或 footer：Closes ENG-123
            - GitHub issue（#123）写在 footer：Closes #123 / Fixes #123
            - 没有相关 issue 不要硬加；不要编造 ID
          '';

        };
      };

      list = {
        summary = false;
      };

      merge = {

        squash = false;
        commit = false;

        rebase = true;
        remove = true;
        verify = true;

        ff = true;
      };

      remove = {
        delete-branch = true;
      };

      switch = {
        cd = true;
      };
    };

    home.shellAliases = {
      wtpr = lib.getExe wtprScript;
      wtc = "wt remove --reap";
      wsc = "wt switch --create";
    };

    programs.zsh.initContent = lib.mkAfter ''
      if command -v wt >/dev/null 2>&1; then
        eval "$(command wt config shell init zsh)"
      fi
    '';
  };
}
