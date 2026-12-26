{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.system.monitor;
  yamlFormat = pkgs.formats.yaml { };
in
{
  config = lib.mkIf cfg.enable {

    home.file.".config/lazyjournal/config.yml" = {
      source = yamlFormat.generate "lazyjournal-config.yml" {
        settings = {
          tailModeLines = 10000;

          updateInterval = 5;

          journalField = "SYSLOG_IDENTIFIER";

          journalPriority = "debug";

          journalBoot = "all";

          mouseDisable = false;

          wrapModeDisable = false;

          colorMode = "default";
        };

        interface = {
          systemLogList = "systemUnits";

          fileLogList = "varlog";

          containerLogList = "docker";

          sinceDateFilterMode = false;
        };

      };
      force = true;
    };
  };
}
