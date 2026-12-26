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
in
{
  imports = [ ./gh-dash.nix ];

  config = lib.mkIf cfg.enable {

    programs.gh = {
      enable = true;

      settings = {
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
