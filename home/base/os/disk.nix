{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.disk.clean;
  iniFormat = pkgs.formats.ini { };
in
{

  config.home = lib.mkIf cfg.enable {
    file.".config/bleachbit/bleachbit.ini" = {
      force = true;

      source = iniFormat.generate "bleachbit.ini" {
        bleachbit = {
          first_start = false;
          version = "6.0.0";
          check_online_updates = false;
          check_beta = false;
          shred = false;
          exit_done = false;
          delete_confirmation = true;
          debug = false;
        };

        "list/shred_drives" = {
          "0" = "${config.home.homeDirectory}/.cache";
        };

        tree = {
          "system.tmp" = true;
          "system.cache" = true;
          "system.trash" = true;
        };
      };
    };

    shellAliases = {
      "bbc" = "bleachbit -p --preset";
      "bbcc" = "bleachbit -c --preset";
      "bbl" = "bleachbit -l";
    };
  };
}
