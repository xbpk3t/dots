{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.oom;
in
{
  options.modules.os.oom = {
    enable = lib.mkEnableOption "OOM protection (earlyoom + systemd-oomd)";

    prefer = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "chromium"
        "chrome"
        "claude"
        "node"
        "MainThread"
        "nix.*"
        "[.]claude-wrapped"
      ];
      description = ''
        Process-name regexes to prefer killing when memory is tight.
        earlyoom matches these against /proc/<pid>/comm only (first 15
        bytes); it does not look at the command line.

        Avoid backslash escapes: nixpkgs passes these through the
        EARLYOOM_ARGS environment string, and systemd's $EARLYOOM_ARGS
        expansion consumes them before earlyoom sees the regex. Use
        character classes (e.g. [.]foo) instead.
      '';
    };

    avoid = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "systemd"
        "sshd"
        "Xvfb"
        "x11vnc"
        "openbox"
        # herdr-core 是会话控制面，自身常驻只有几 MB；它一死就没有东西能
        # 回收会话（herdr 起的 transient unit 是 Restart=no），agt 上只能
        # reboot。宁可让 earlyoom 去杀 claude。
        "herdr-core"
      ];
      description = ''
        Process-name regexes to avoid killing, so the box stays reachable.
      '';
    };

    extraPrefer = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Entries appended to `prefer` without replacing its default.";
    };

    extraAvoid = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Entries appended to `avoid` without replacing its default.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.oomd = {
      enable = true;
      enableUserSlices = true;
    };

    services.earlyoom = {
      enable = true;
      reportInterval = 0;
      # earlyoom 只匹配 /proc/<pid>/comm，不含路径，锚定首尾即可。
      extraArgs = [
        "--prefer"
        "^(${lib.concatStringsSep "|" (cfg.prefer ++ cfg.extraPrefer)})$"
        "--avoid"
        "^(${lib.concatStringsSep "|" (cfg.avoid ++ cfg.extraAvoid)})$"
      ];
    };
  };
}
