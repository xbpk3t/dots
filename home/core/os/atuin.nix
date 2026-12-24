{ config, ... }:
{
  config.programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    daemon.enable = true;
    settings = {
      auto_sync = true;
      sync_frequency = "30m";
      sync_address = "https://api.atuin.sh";

      daemon.sync_frequency = "10m";

      network_connect_timeout = 15;

      key_path = config.sops.secrets.AUTIN_KEY.path;

      search_mode = "fuzzy";

      filter_mode = "global";
      style = "compact";
      inline_height = 20;
      dialect = "us";
      timezone = "local";
      show_preview = false;
      history_filter = [
        "__jetbrains_intellij_run_generator.*"
      ];
    };
  };
}
