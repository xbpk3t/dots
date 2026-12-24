{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.infra.logrotate;
in
{
  options.modules.infra.logrotate = {
    enable = lib.mkEnableOption "logrotate (file-based log rotation)";

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "logrotate configuration passed to services.logrotate.settings.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.logrotate = {
      enable = true;
      inherit (cfg) settings;
    };
  };
}
