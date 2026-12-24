{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.herdr-core;
  tomlFormat = pkgs.formats.toml { };
in
{
  options.modules.os.herdr-core = with lib; {
    enable = mkEnableOption "Herdr core runtime (hc CLI; SSH-reachable by herdr-app)";

    settings = mkOption {
      inherit (tomlFormat) type;
      default = { };
      description = "Contents of ~/.config/herdr-core/config.toml (core only reads it).";
    };

    installPackage = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Install herdr-core into the HM profile. Disable when the host provides
        its own package/wrappers: ~/.nix-profile/bin/hc would shadow them.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optionals cfg.installPackage [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr-core
    ];

    xdg.configFile."herdr-core/config.toml" = lib.mkIf (cfg.settings != { }) {
      source = tomlFormat.generate "herdr-core-config.toml" cfg.settings;
    };
  };
}
