{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.zzz;
in
{
  options.modules.zzz.enable = lib.mkEnableOption "misc tools (docs API env vars)";

  config = lib.mkIf cfg.enable {

    home.sessionVariables = {
      GOOGLE_CLOUD_API_KEY = "$(cat ${config.sops.secrets.GOOGLE_CLOUD_API_KEY.path})";
      TMDB_API_KEY = "$(cat ${config.sops.secrets.API_TMDB.path})";
    };
  };

}
