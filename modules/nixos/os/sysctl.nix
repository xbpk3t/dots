{
  config,
  hostMeta,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.os.sysctl;
  hardware = hostMeta.hardware or null;
  hardwareComplete =
    hardware == null
    || (hardware ? cpuCores && hardware ? memGiB && hardware ? bwMbps && hardware ? rttMs);
  derived = mylib.hardwareProfile.profileFor (
    if hardware == null then null else hardware.memGiB or null
  );

  memGiB = if hardware == null then null else hardware.memGiB or null;
  cpuCores = if hardware == null then null else hardware.cpuCores or null;
  zramProfile = mylib.kernelTuning.mkZramProfile { inherit memGiB cpuCores; };

  sysctl =
    (
      if hardware == null then
        mylib.kernelTuning.mkDefaultSysctl
      else
        mylib.kernelTuning.mkSysctl (
          hardware
          // {
            inherit (cfg) mode;
            zramEnabled = config.zramSwap.enable;
          }
        )
    )
    // mylib.kernelTuning.mkMemoryPolicy {
      inherit (cfg) oomKillAllocatingTask overcommitMemory;
    };
in
{
  options.modules.os.sysctl = {
    mode = lib.mkOption {
      type = lib.types.enum [
        "steady"
        "bal"
        "perf"
        "aggr"
      ];
      default = derived.mode;
      description = ''
        Sysctl tuning mode. Defaults from hostMeta.hardware.memGiB via
        lib/hardware-profile.nix; override only for role-specific tuning.
      '';
    };

    oomKillAllocatingTask = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether the kernel should kill the task that triggered the OOM
        (vm.oom_kill_allocating_task=1) instead of the highest oom_score task.
        Defaults to false; build-heavy hosts may opt in.
      '';
    };

    overcommitMemory = lib.mkOption {
      type = lib.types.ints.between 0 2;
      default = 1;
      description = ''
        Value for vm.overcommit_memory. 0 = heuristic, 1 = always overcommit,
        2 = strict accounting. Kept at 1 by default because Nix builds fork
        heavily; pair with cgroup memory limits on small hosts.
      '';
    };
  };

  config = {
    assertions = [
      {
        assertion = hardwareComplete;
        message = "hostMeta.hardware must provide cpuCores, memGiB, bwMbps, rttMs (or be omitted)";
      }
    ];

    zramSwap = {
      enable = lib.mkDefault true;
      algorithm = lib.mkDefault zramProfile.algorithm;
      priority = lib.mkDefault zramProfile.priority;
      memoryPercent = lib.mkDefault zramProfile.memoryPercent;
      memoryMax = lib.mkDefault zramProfile.memoryMax;
    };

    boot.kernel.sysctl = sysctl;

    # systemd-sysctl 晚于 systemd-modules-load；显式加载 nf_conntrack，
    # 否则 net.netfilter.nf_conntrack_* 会被静默跳过。
    boot.kernelModules = [ "nf_conntrack" ];
  };
}
