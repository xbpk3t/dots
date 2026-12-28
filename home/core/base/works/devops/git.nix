{
  userMeta,
  editorMeta,
  ...
}:
let
  inherit (userMeta) mail;
in
{
  programs.git = {
    enable = true;
    lfs.enable = true;
    signing.format = null;

    ignores = [
      "*~"
      ".DS_Store"
      "*.log"
      ".gitkeep"
      ".idea"
    ];

    settings = {
      alias = {
        br = "branch --sort=-committerdate";
        co = "checkout";
        df = "diff";
        com = "commit -a";
        gs = "stash";
        gp = "pull";
        lg = "log --graph --pretty=format:'%Cred%h%Creset - %C(yellow)%d%Creset %s %C(green)(%cr)%C(bold blue) <%an>%Creset' --abbrev-commit";

        wt-diff = "log main..HEAD --oneline";
      };

      user = {
        name = "xbpk3t";
        email = mail;
      };

      core = {
        autocrlf = "input";
        filemode = false;
        editor = editorMeta.command;
        ignorecase = false;
      };
      init = {
        defaultBranch = "main";
      };

      pull = {
        rebase = true;
      };

      push = {
        default = "simple";
        autoSetupRemote = true;
      };
      rebase.autostash = true;
      credential.helper = "cache --timeout=7200";
      merge.conflictStyle = "diff3";
      rerere.enabled = true;
      branch.sort = "-committerdate";

      log = {
        decorate = "full";
        date = "iso";
      };
    };
  };
}
