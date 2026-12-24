{
  lib,
  pkgs,
  config,
  ...
}:
{
  home = {
    sessionPath = [
      "$HOME/.local/bin"
      "$HOME/.nix-profile/bin"
      "$HOME/go/bin"
      "$HOME/.bun/bin"
    ];

    sessionVariables = {

      LANG = "en_US.UTF-8";
      LC_CTYPE = "en_US.UTF-8";
      LC_COLLATE = "C";
    }
    // (lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      WINEPREFIX = config.xdg.dataHome + "/wine";
      LESSHISTFILE = config.xdg.cacheHome + "/less/history";
      LESSKEY = config.xdg.configHome + "/less/lesskey";
      DELTA_PAGER = "less -R";
    })
    // (lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      BASH_SILENCE_DEPRECATION_WARNING = "1";
    });
  };

  programs = {
    bash = {
      enable = true;
    };

    bat = {
      enable = true;
      extraPackages = with pkgs.bat-extras; [
        batdiff
      ];

    };

    eza = {
      enable = true;
      enableZshIntegration = true;
      git = true;

      icons = "auto";

      extraOptions = [
        "--group-directories-first"
        "--no-quotes"
        "--header"
        "--icons=always"
        "--classify"
        "--hyperlink"
      ];
    };
    fd = {
      enable = true;
      hidden = true;
      ignores = [
        ".git/"
        "node_modules/"
      ];
    };
    ripgrep = {
      enable = true;

      arguments = [
        "--smart-case"
        "--line-number"
        "--column"
        "--no-heading"
        "--color=always"
        "--max-columns=300"
        "--max-columns-preview"
        "--max-filesize=10M"
      ];
    };
    ripgrep-all = {
      enable = true;
      custom_adapters = [ ];
    };

    zoxide = {
      enable = true;
      enableZshIntegration = true;
      options = [
      ];
    };
  };
}
