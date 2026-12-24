{
  config,
  editorMeta,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.devops.git.gh-extensions;
  g = mylib.pkgsMeta { inherit pkgs; };

  # gh-dash/gh 在无桌面环境（远程 VPS 经 herdr-app）下没有 xclip/wl-copy/xdg-open：
  # 本地桌面仍走系统剪贴板/浏览器；headless 回退到 OSC 52（herdr-app/Ghostty 支持）。
  clipCopy = pkgs.writeShellApplication {
    name = "gh-clip-copy";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      if [ "$(uname -s)" = Darwin ] && command -v pbcopy >/dev/null 2>&1; then
        exec pbcopy
      fi
      if [ -n "''${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then
        exec wl-copy
      fi
      if [ -n "''${DISPLAY:-}" ] && command -v xclip >/dev/null 2>&1; then
        exec xclip -selection clipboard
      fi
      if [ -n "''${DISPLAY:-}" ] && command -v xsel >/dev/null 2>&1; then
        exec xsel --input --clipboard
      fi
      payload="$(base64 -w0)"
      if exec 3>/dev/tty 2>/dev/null; then
        printf '\033]52;c;%s\007' "$payload" >&3
      else
        printf '\033]52;c;%s\007' "$payload"
      fi
    '';
  };

  browserOpen = pkgs.writeShellApplication {
    name = "gh-browser-open";
    runtimeInputs = [
      pkgs.coreutils
      clipCopy
    ];
    text = ''
      url="''${1:-}"
      if [ -z "$url" ]; then
        echo "usage: gh-browser-open <url>" >&2
        exit 2
      fi
      if [ "$(uname -s)" = Darwin ] && command -v open >/dev/null 2>&1; then
        exec open "$url"
      fi
      if [ -n "''${WAYLAND_DISPLAY:-}" ] || [ -n "''${DISPLAY:-}" ]; then
        if command -v xdg-open >/dev/null 2>&1; then
          exec xdg-open "$url"
        fi
      fi
      if command -v wslview >/dev/null 2>&1; then
        exec wslview "$url"
      fi
      printf '%s' "$url" | gh-clip-copy
    '';
  };
in
{
  imports = [ ./gh-dash.nix ];

  config = lib.mkIf cfg.enable {

    programs.gh = {
      enable = true;

      settings = {
        browser = "${browserOpen}/bin/gh-browser-open";
        git_protocol = "https";

        editor = editorMeta.command;

        prompt = "enabled";

        pager = "less";

        aliases = {
          co = "pr checkout";
          pv = "pr view";
          pc = "pr create";
          pm = "pr merge";
          pcf = "pr create --fill";

          iv = "issue view";
          ic = "issue create";

          rc = "repo clone";
          rv = "repo view";
          rf = "repo fork";

          wv = "workflow view";
          wr = "workflow run";

          rv-release = "release view";
          rc-release = "release create";

          profile = "api user";

          st = "status";
          sync = "repo sync";
        };
      };

      extensions = g.works.devops.git.gh-extensions;
    };

    programs.zsh.shellAliases = {
    };

    home = {
      packages = [
        clipCopy
        browserOpen
      ];

      sessionVariables = {
        GITHUB_TOKEN = lib.mkForce "$(cat ${config.sops.secrets.GITHUB_TOKEN.path})";

        RESEND_TOKEN = "$(cat ${config.sops.secrets.RESEND_TOKEN.path})";
      };

      sessionVariablesExtra = lib.mkAfter ''
        # Keep GITHUB_TOKEN as the single secret source, then derive compatibility names
        # after hm-session-vars.sh has exported it. Putting these in home.sessionVariables
        # would be order-sensitive because Home Manager emits attrs alphabetically.
        if [ -n "$GITHUB_TOKEN" ]; then
          export GH_TOKEN="$GITHUB_TOKEN"
          export CODEX_GITHUB_PERSONAL_ACCESS_TOKEN="$GITHUB_TOKEN"
          export GITHUB_PERSONAL_ACCESS_TOKEN="$GITHUB_TOKEN"
          export NIX_CONFIG="access-tokens = github.com=$GITHUB_TOKEN"
        fi
      '';
    };
  };
}
