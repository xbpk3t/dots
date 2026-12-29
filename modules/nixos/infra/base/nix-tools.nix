{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cacheSettings = mylib.nixCacheSettings;
  cfg = config.modules.infra.nix-tools;
in
{
  options.modules.infra.nix-tools = {
    enable = lib.mkEnableOption "Nix management tools (nh, cache settings, sudo env)";

    gc = {
      automatic = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable the periodic Nix garbage collector.";
      };

      dates = lib.mkOption {
        type = lib.types.either lib.types.str (lib.types.listOf lib.types.str);
        default = "weekly";
        description = "systemd calendar expression(s) for the Nix GC timer.";
      };

      keepGenerations = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = ''
          Keep only the last N system generations before each GC run.

          nix-collect-garbage has no count-based option (only
          --delete-old/--delete-older-than), so this is implemented with
          `nix-env -p /nix/var/nix/profiles/system --delete-generations +N`
          in the nix-gc service's preStart. `null` disables count-based
          pruning.
        '';
      };

      maxAge = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = "8d";
        description = ''
          Pass `--delete-older-than <maxAge>` to nix-collect-garbage
          (for example "7d"). Applies to every profile found under
          /nix/var/nix/profiles. `null` disables the age-based safety net.
        '';
      };

      optimise = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable periodic `nix store optimise` (retroactive hardlink dedup).";
      };

      minFree = lib.mkOption {
        type = lib.types.ints.positive;
        default = 128000000;
        description = "Free disk space (bytes) that triggers GC during builds.";
      };

      maxFree = lib.mkOption {
        type = lib.types.ints.positive;
        default = 1000000000;
        description = "Free disk space (bytes) that an automatic GC aims for.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      nh
    ];

    nix = {
      settings = {
        auto-optimise-store = true;
        connect-timeout = 10;
        log-lines = 25;

        min-free = lib.mkDefault cfg.gc.minFree;
        max-free = lib.mkDefault cfg.gc.maxFree;
        trusted-users = [ "@wheel" ];
        inherit (cacheSettings) substituters;
        trusted-public-keys = cacheSettings.trustedPublicKeys;
        trusted-substituters = cacheSettings.substituters;
        # https://github.com/NixOS/nix/issues/11728
        download-buffer-size = 524288000;

        max-jobs = lib.mkDefault 2;
        cores = lib.mkDefault 2;

        warn-dirty = false;

        accept-flake-config = true;
      };
      extraOptions = ''
        experimental-features = nix-command flakes
      '';

      gc = {
        automatic = lib.mkDefault cfg.gc.automatic;
        dates = lib.mkDefault cfg.gc.dates;
        options = lib.mkDefault (
          lib.optionalString (cfg.gc.maxAge != null) "--delete-older-than ${cfg.gc.maxAge}"
        );
      };

      optimise.automatic = lib.mkDefault cfg.gc.optimise;

      channel.enable = false;
    };

    systemd.services.nix-gc.preStart =
      lib.mkIf (config.nix.gc.automatic && cfg.gc.keepGenerations != null)
        ''
          ${config.nix.package}/bin/nix-env -p /nix/var/nix/profiles/system --delete-generations +${toString cfg.gc.keepGenerations}
        '';

    security.sudo.extraConfig = ''
      Defaults env_keep += "NO_COLOR"
    '';

  };
}
