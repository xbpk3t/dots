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

    holdMemoryMax = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "systemd MemoryMax for herdr-core hc-hold transient units (user slice drop-in).";
    };

    holdMemorySwapMax = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "systemd MemorySwapMax for herdr-core hc-hold transient units (user slice drop-in).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optionals cfg.installPackage [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr-core
    ];

    xdg.configFile = lib.mkMerge [
      (lib.mkIf (cfg.settings != { }) {
        "herdr-core/config.toml".source = tomlFormat.generate "herdr-core-config.toml" cfg.settings;
      })
      (lib.mkIf (cfg.holdMemoryMax != null || cfg.holdMemorySwapMax != null) {
        "systemd/user/hc-hold-.service.d/memory.conf".text = ''
          [Service]
          ${lib.optionalString (cfg.holdMemoryMax != null) "MemoryMax=${cfg.holdMemoryMax}"}
          ${lib.optionalString (cfg.holdMemorySwapMax != null) "MemorySwapMax=${cfg.holdMemorySwapMax}"}
        '';
      })
    ];
  };
}
