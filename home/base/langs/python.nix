{
  lib,
  config,
  ...
}:
let
  cfg = config.modules.langs.python.runtime;
in
{
  config = lib.mkIf cfg.enable {

    programs.uv = {
      enable = true;

      settings = {
        exclude-newer = "7 days";
        python-downloads = "never";
        python-preference = "system";
      };
    };

  };
}
