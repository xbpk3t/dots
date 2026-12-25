{
  lib,
  pkgs,
  config,
  editorMeta,
  ...
}:
{
  modules.os.zsh.tools.enable = lib.mkDefault true;

  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;
    autocd = true;

    enableCompletion = true;
    enableVteIntegration = true;

    completionInit = ''
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}' 'r:|=*' 'l:|=* r:|=*'
      zstyle ':completion:*' use-cache on
      zstyle ':completion:*' cache-path "${config.home.homeDirectory}/.zsh/cache"
      zstyle ':completion:*' menu select

      autoload -Uz compinit
      compinit -C -d "${config.home.homeDirectory}/.zcompdump"
    '';

    syntaxHighlighting = {
      enable = true;
      styles = {
        "unknown-token" = "fg=red,bold";
      };
    };

    autosuggestion = {
      enable = true;
      strategy = [
        "history"
      ];
      highlight = "fg=8";
    };

    setOptions = [
      "hist_verify"
      "hist_no_store"
      "hist_find_no_dups"
      "hist_reduce_blanks"
      "no_beep"

      "correct"
      "cdable_vars"
      "check_jobs"
      "no_case_glob"
      "extended_glob"
      "nomatch"
      "notify"
      "pushd_ignore_dups"
      "pushd_silent"
      "auto_pushd"
    ];

    shellAliases = {
      "-" = "cd -";
      "..." = "../..";
      "...." = "../../..";
      "....." = "../../../..";
      "......" = "../../../../..";
      "-1" = "cd -1";
      "-2" = "cd -2";
      "-3" = "cd -3";
      "-4" = "cd -4";
      "-5" = "cd -5";

      "_" = "sudo ";
      "c" = "clear";

      "cat" = "bat";
      "find" = "fd --hidden";
      "grep" = "rg";

      ll = "eza -la";

      "md" = "mkdir -p";
      "rd" = "rmdir";

      "vim" = "LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 ${editorMeta.command}";

      ps = "procs";

      t = "btop";
      yz = lib.mkIf (config.modules.os.yazi.enable or false) "yazi";
      lg = "lazygit";
      v = "${editorMeta.command} .";
    };

    history = {
      size = 10000;
      save = 10000;
      ignoreDups = true;
      ignoreSpace = true;
      expireDuplicatesFirst = true;
    };

    initContent = lib.mkMerge [
      (lib.mkOrder 550 ''
        mkcd() {
          if [[ $# -eq 0 ]]; then
            echo "Usage: mkcd <directory>"
            return 1
          fi
          mkdir -p "$1" && cd "$1" || return
        }
      '')

      (lib.mkOrder 600 ''
        source <(${pkgs.carapace}/bin/carapace _carapace zsh)
      '')

      (lib.mkOrder 650 ''
        source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
      '')
    ];

    logoutExtra = "";

  };
}
