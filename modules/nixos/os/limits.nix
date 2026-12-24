{
  config,
  hostMeta,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.os.limits;
  memGiB = hostMeta.hardware.memGiB or null;
  derived = mylib.hardwareProfile.profileFor memGiB;

  baseline = [
    {
      domain = "*";
      type = "hard";
      item = "core";
      value = "0";
    }
  ];

  high = [
    {
      domain = "*";
      type = "-";
      item = "core";
      value = "0";
    }
    {
      domain = "*";
      type = "-";
      item = "data";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "fsize";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "sigpending";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "memlock";
      value = "67108864";
    }
    {
      domain = "*";
      type = "-";
      item = "nofile";
      value = "1048576";
    }
    {
      domain = "*";
      type = "-";
      item = "msgqueue";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "stack";
      value = "32768";
    }
    {
      domain = "*";
      type = "hard";
      item = "stack";
      value = "65536";
    }
    {
      domain = "*";
      type = "-";
      item = "cpu";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "nproc";
      value = "65536";
    }
    {
      domain = "*";
      type = "-";
      item = "as";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "-";
      item = "locks";
      value = "unlimited";
    }
  ];
in
{
  options.modules.os.limits = {
    enable = lib.mkEnableOption "PAM login resource limits";

    profile = lib.mkOption {
      type = lib.types.enum [
        "baseline"
        "high"
      ];
      default = derived.limits;
      description = ''
        `baseline` keeps core dumps disabled (core=0).
        `high` raises per-process limits for high-concurrency/build/debug
        workstations; it remains bounded (memlock 64 GiB, nproc 65536).
        Defaults from hostMeta.hardware.memGiB via lib/hardware-profile.nix.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    security.pam.loginLimits = if cfg.profile == "high" then high else baseline;
  };
}
