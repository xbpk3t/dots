{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.shell.dev-env;
in
{
  config = lib.mkIf cfg.enable {

    programs.direnv = {
      enable = true;
      silent = false;

      package = pkgs.direnv;
      nix-direnv = {
        enable = true;
        package = pkgs.nix-direnv;
      };

      enableZshIntegration = true;

      config = {
        global = {
          warn_timeout = "24h";
        };
      };
    };
  };
}
