{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.memwatch;
in
{
  options.modules.os.memwatch = with lib; {
    enable = mkEnableOption "periodic cgroup memory pressure sampling into the journal";

    intervalSec = mkOption {
      type = types.ints.positive;
      default = 30;
      description = "采样间隔（秒）。
        30s 的粒度对 4G 机器足够，一天约 1.4 万行，journal 压力可忽略。";
    };

    cgroups = mkOption {
      type = types.listOf types.str;
      default = [ "user.slice" ];
      description = ''
        要采样的 cgroup v2 路径（相对 /sys/fs/cgroup）。
        路径不存在时该轮跳过，不会报错。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.memwatch = {
      description = "Sample cgroup memory pressure and events into the journal";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-journald.socket" ];

      path = [
        pkgs.coreutils
        pkgs.gawk
      ];
      serviceConfig = mylib.systemdHardening // {
        Type = "simple";
        Restart = "always";
        RestartSec = 10;
        Nice = 10;
        DynamicUser = true;
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        NoNewPrivileges = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        RestrictAddressFamilies = [ "AF_UNIX" ];
      };

      environment = {
        MEMWATCH_CGROUPS = lib.concatStringsSep " " cfg.cgroups;
        MEMWATCH_INTERVAL = toString cfg.intervalSec;
      };

      script = ''
        set -u

        cgroup_line() {
          cg=$1
          d=/sys/fs/cgroup/$cg
          [ -r "$d/memory.events" ] || return 0

          cur=$(( $(cat "$d/memory.current") / 1048576 ))
          anon=$(awk '$1 == "anon" { print int($2 / 1048576) }' "$d/memory.stat")
          file=$(awk '$1 == "file" { print int($2 / 1048576) }' "$d/memory.stat")
          swap=$(cat "$d/memory.swap.current" 2>/dev/null || echo 0)
          swap=$(( swap / 1048576 ))
          high=$(awk '$1 == "high" { print $2 }' "$d/memory.events")
          maxev=$(awk '$1 == "max" { print $2 }' "$d/memory.events")
          oomkill=$(awk '$1 == "oom_kill" { print $2 }' "$d/memory.events")
          psi=$(awk '$1 == "full" { sub(/avg10=/, "", $2); print $2 }' "$d/memory.pressure" 2>/dev/null || echo 0)

          echo "memwatch cg=$cg cur=''${cur}M anon=''${anon}M file=''${file}M swap=''${swap}M high=''${high} max=''${maxev} oom_kill=''${oomkill} psi_full_avg10=''${psi}"
        }

        while :; do
          for cg in $MEMWATCH_CGROUPS; do
            cgroup_line "$cg"
          done

          avail=$(( $(awk '$1 == "MemAvailable:" { print int($2 / 1024) }' /proc/meminfo) ))
          swapfree=$(( $(awk '$1 == "SwapFree:" { print int($2 / 1024) }' /proc/meminfo) ))
          psi=$(awk '$1 == "full" { sub(/avg10=/, "", $2); print $2 }' /proc/pressure/memory)
          echo "memwatch global avail=''${avail}M swapfree=''${swapfree}M psi_full_avg10=''${psi}"

          sleep "$MEMWATCH_INTERVAL"
        done
      '';
    };
  };
}
