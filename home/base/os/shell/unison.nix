{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.unison;
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
in
{
  options.modules.os.unison = with lib; {
    enable = mkEnableOption "Declarative Unison sync pairs";

    pairs = mkOption {
      type = with types; attrsOf attrs;
      default = { };
      description = "Direct passthrough to Home Manager services.unison.pairs.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.unison = {
      enable = isLinux;
      pairs = lib.mkIf isLinux cfg.pairs;
    };
  };
}
