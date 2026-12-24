{ pkgs, ... }:
{
  programs.fzf = {
    enable = true;

    enableZshIntegration = true;

    package = pkgs.fzf;

    defaultCommand = "fd --type f --hidden --follow --exclude .git --exclude node_modules";

    defaultOptions = [
      "--margin=1"
      "--layout=reverse"
      "--border=none"
      "--info='hidden'"
      "--header=''"
      "--prompt='/ '"
      "-i"
      "--no-bold"

    ];

    fileWidget.command = "fd --type f --hidden --follow --exclude .git --exclude node_modules";

    changeDirWidget.command = "fd --type d --hidden --follow --exclude .git --exclude node_modules";

    historyWidget.command = "";
    historyWidget.options = [
      "--sort"
      "--exact"
    ];

    tmux = {
      enableShellIntegration = true;
      shellIntegrationOptions = [
        "-d40%"
        "-m"
      ];
    };

  };
}
