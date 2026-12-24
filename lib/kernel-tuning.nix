{ lib }:
let
  inherit (lib) max min;

  clamp =
    lo: hi: x:
    max lo (min hi x);
  roundUp = x: align: ((x + align - 1) / align) * align;
  bdpBytes = bwMbps: rttMs: bwMbps * rttMs * 125;

  smallMemGiB = 8;

  defaultConntrack = {
    floor = 262144;
    cap = 4194304;
    perGiB = 16384;
  };

  modeTable = {
    steady = {
      factorNum = 1;
      factorDen = 1;
      capPct = 2;
      backlogMult = 1;
      conntrack = {
        floor = 65536;
        cap = 65536;
        perGiB = 0;
      };
      tcpEstablishedTimeout = 86400;
    };
    bal = {
      factorNum = 2;
      factorDen = 1;
      capPct = 4;
      backlogMult = 2;
    };
    perf = {
      factorNum = 3;
      factorDen = 1;
      capPct = 8;
      backlogMult = 3;
    };
    aggr = {
      factorNum = 4;
      factorDen = 1;
      capPct = 12;
      backlogMult = 4;
    };
  };

  mkSysctl =
    {
      bwMbps,
      rttMs,
      memGiB,
      mode ? "perf",
      cc ? "bbr",
      qdisc ? "fq",
      cpuCores ? null,
      zramEnabled ? false,
      isSsd ? true,
    }:
    let
      m =
        if builtins.hasAttr mode modeTable then
          modeTable.${mode}
        else
          throw "modules.os.sysctl.mode: unknown mode '${mode}' (allowed: ${lib.concatStringsSep ", " (builtins.attrNames modeTable)})";

      cores = if cpuCores == null then 1 else cpuCores;

      ramGiB = memGiB;
      ramBytes = memGiB * 1024 * 1024 * 1024;

      swappiness =
        if zramEnabled then
          (if ramGiB <= smallMemGiB then 100 else 60)
        else if isSsd then
          60
        else
          20;

      nicMbps = bwMbps;
      has10g = nicMbps >= 10000;
      has1g = nicMbps >= 1000;

      bdp = bdpBytes bwMbps rttMs;
      scaledBdp = (bdp * m.factorNum) / m.factorDen;
      capBytes = (ramBytes * m.capPct) / 100;
      rounded = roundUp scaledBdp 4096;
      minBuf = 1024 * 1024;
      bufMax = max minBuf (min rounded capBytes);

      baseBuf =
        if has10g then
          33554432
        else if has1g then
          16777216
        else
          4194304;

      rmemMax = max baseBuf bufMax;
      wmemMax = max baseBuf bufMax;

      rmemDefault = 2097152;
      wmemDefault = 2097152;

      tcpRmem = if has10g then "4096 262144 ${toString rmemMax}" else "4096 131072 ${toString rmemMax}";

      tcpWmem = if has10g then "4096 262144 ${toString wmemMax}" else "4096 131072 ${toString wmemMax}";

      minFreeKb = clamp 65536 524288 (ramGiB * 4096);

      pidMax = clamp 32768 4194304 (ramGiB * 16384);
      fileMax = clamp 65536 26214400 (ramGiB * 262144);

      somaxconn = clamp 4096 65535 (cores * 512);
      synBacklog = clamp 8192 262144 (cores * 1024);

      netdevBacklog = (if has10g then 250000 else 30000) * m.backlogMult;
      netdevBudget = clamp 300 1000 (cores * 20);
      netdevBudgetUsecs = clamp 2000 16000 (if nicMbps <= 1000 then 4000 else 8000);

      shmmax = (ramBytes * 90) / 100;
      shmall = shmmax / 4096;
      shmmni = max 4096 (ramGiB * 32);

      tcpAdvWinScale = if has10g then 1 else 2;

      conntrack = m.conntrack or defaultConntrack;
      nfConntrackMax = clamp conntrack.floor conntrack.cap (ramGiB * conntrack.perGiB);

      inotifyInstances = clamp 8192 65536 (ramGiB * 32);
      inotifyWatches = clamp 1048576 16777216 (ramGiB * 65536);

      maxUserNamespaces = clamp 5000 30000 (ramGiB * 256);

    in
    {

      "kernel.pid_max" = pidMax;
      "kernel.threads-max" = pidMax;

      "kernel.sched_cfs_bandwidth_slice_us" = 3000;
      "kernel.sched_rt_runtime_us" = 980000;
      "kernel.sched_autogroup_enabled" = 0;

      "kernel.shmmax" = shmmax;
      "kernel.shmall" = shmall;
      "kernel.shmmni" = shmmni;

      "kernel.sysrq" = 1;
      "kernel.panic" = 10;
      "kernel.panic_on_oops" = 1;

      "kernel.numa_balancing" = if cores >= 32 then 1 else 0;

      "kernel.core_pattern" = "core_%e";
      "kernel.printk" = "3 4 1 3";

      "kernel.randomize_va_space" = 2;
      "kernel.dmesg_restrict" = 1;
      "kernel.kptr_restrict" = 1;
      "kernel.perf_event_paranoid" = 2;
      "kernel.core_uses_pid" = 1;

      "kernel.keys.root_maxkeys" = clamp 10000 2000000 (ramGiB * 4096);
      "kernel.keys.root_maxbytes" = clamp 1000000 50000000 (ramGiB * 100000);
      "kernel.keys.maxkeys" = clamp 1000 4000 (ramGiB * 16);
      "kernel.keys.maxbytes" = clamp 1000000 4000000 (ramGiB * 16000);
      "user.max_user_namespaces" = maxUserNamespaces;
      "user.max_ipc_namespaces" = maxUserNamespaces;
      "user.max_pid_namespaces" = maxUserNamespaces;
      "user.max_net_namespaces" = maxUserNamespaces;
      "user.max_mnt_namespaces" = maxUserNamespaces;
      "user.max_uts_namespaces" = maxUserNamespaces;

      "vm.swappiness" = swappiness;

      "vm.dirty_ratio" = if ramGiB >= 16 then 10 else 15;
      "vm.dirty_background_ratio" = if ramGiB >= 16 then 3 else 5;
      "vm.dirty_expire_centisecs" = 1000;
      "vm.dirty_writeback_centisecs" = 100;

      "vm.min_free_kbytes" = minFreeKb;

      "vm.vfs_cache_pressure" = 50;

      "vm.zone_reclaim_mode" = 0;

      "vm.overcommit_ratio" = 50;

      "vm.max_map_count" = 1048576;
      "vm.page-cluster" = 0;

      "vm.panic_on_oom" = 0;

      "vm.nr_hugepages" = 0;
      "vm.hugetlb_shm_group" = 0;

      "net.core.rmem_max" = rmemMax;
      "net.core.wmem_max" = wmemMax;
      "net.core.rmem_default" = rmemDefault;
      "net.core.wmem_default" = wmemDefault;

      "net.core.optmem_max" = 4194304;

      "net.core.netdev_max_backlog" = netdevBacklog;

      "net.core.netdev_budget" = netdevBudget;
      "net.core.netdev_budget_usecs" = netdevBudgetUsecs;
      "net.core.dev_weight" = 64;

      "net.core.somaxconn" = somaxconn;

      "net.core.busy_poll" = 0;
      "net.core.busy_read" = 0;

      "net.core.default_qdisc" = qdisc;

      "net.ipv4.tcp_rmem" = tcpRmem;
      "net.ipv4.tcp_wmem" = tcpWmem;

      "net.ipv4.tcp_mem" = "786432 1048576 26777216";
      "net.ipv4.udp_mem" = "4194304 8388608 16777216";
      "net.ipv4.udp_rmem_min" = 16384;
      "net.ipv4.udp_wmem_min" = 16384;

      "net.ipv4.tcp_congestion_control" = cc;
      "net.ipv4.tcp_window_scaling" = 1;
      "net.ipv4.tcp_timestamps" = 1;
      "net.ipv4.tcp_sack" = 1;
      "net.ipv4.tcp_dsack" = 1;
      "net.ipv4.tcp_adv_win_scale" = tcpAdvWinScale;

      "net.ipv4.tcp_fastopen" = 3;
      "net.ipv4.tcp_slow_start_after_idle" = 0;
      "net.ipv4.tcp_max_syn_backlog" = synBacklog;
      "net.ipv4.tcp_max_tw_buckets" = 2000000;
      "net.ipv4.tcp_fin_timeout" = 10;
      "net.ipv4.tcp_tw_reuse" = 1;
      # tw_recycle 已废弃，保持关闭避免 NAT/移动网络异常
      "net.ipv4.tcp_tw_recycle" = 0;
      "net.ipv4.tcp_synack_retries" = 2;
      "net.ipv4.tcp_syn_retries" = 2;
      "net.ipv4.tcp_syncookies" = 1;

      "net.ipv4.tcp_abort_on_overflow" = 0;
      "net.ipv4.tcp_orphan_retries" = 1;
      "net.ipv4.tcp_max_orphans" = clamp 32768 262144 (ramGiB * 16384);

      "net.ipv4.tcp_mtu_probing" = 1;
      "net.ipv4.tcp_moderate_rcvbuf" = 1;
      "net.ipv4.tcp_notsent_lowat" = 16384;
      "net.ipv4.tcp_low_latency" = 1;
      "net.ipv4.tcp_no_metrics_save" = 1;
      "net.ipv4.tcp_early_retrans" = 3;
      "net.ipv4.tcp_retries2" = 8;
      "net.ipv4.tcp_frto" = 2;
      "net.ipv4.tcp_fack" = 1;
      "net.ipv4.tcp_ecn" = 1;
      "net.ipv4.tcp_ecn_fallback" = 1;
      "net.ipv4.tcp_rfc1337" = 0;
      "net.ipv4.tcp_stdurg" = 0;
      "net.ipv4.tcp_autocorking" = 0;
      "net.ipv4.tcp_delack_min" = 10;

      "net.ipv4.tcp_keepalive_time" = 600;
      "net.ipv4.tcp_keepalive_intvl" = 10;
      "net.ipv4.tcp_keepalive_probes" = 6;

      "net.ipv4.ip_local_port_range" = "1024 65535";

      "net.ipv4.ip_no_pmtu_disc" = 0;

      "net.ipv4.neigh.default.gc_stale_time" = 120;
      "net.ipv4.neigh.default.gc_thresh3" = 8192;
      "net.ipv4.neigh.default.gc_thresh2" = 4096;
      "net.ipv4.neigh.default.gc_thresh1" = 1024;
      "net.ipv4.neigh.default.unres_qlen" = 10000;

      "net.ipv4.route.gc_timeout" = 100;

      "net.ipv4.icmp_echo_ignore_all" = 0;
      "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
      "net.ipv4.icmp_ignore_bogus_error_responses" = 1;

      # 反向路径过滤：改为 loose（2）以兼容 Tailscale、overlay 网络等非对称路由场景
      "net.ipv4.conf.all.rp_filter" = 2;
      "net.ipv4.conf.default.rp_filter" = 2;

      "net.ipv4.conf.all.arp_filter" = 1;
      "net.ipv4.conf.all.arp_announce" = 2;
      "net.ipv4.conf.default.arp_announce" = 2;
      "net.ipv4.conf.all.arp_ignore" = 1;
      "net.ipv4.conf.default.arp_ignore" = 1;

      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.secure_redirects" = 0;
      "net.ipv4.conf.default.secure_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
      "net.ipv4.conf.all.accept_source_route" = 0;
      "net.ipv4.conf.default.accept_source_route" = 0;

      "net.ipv4.conf.all.log_martians" = 0;

      "net.ipv4.conf.all.route_localnet" = 0;

      "net.ipv6.conf.all.disable_ipv6" = 0;
      "net.ipv6.conf.default.disable_ipv6" = 0;
      "net.ipv6.conf.lo.disable_ipv6" = 0;

      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
      "net.ipv6.conf.all.accept_ra" = 0;
      "net.ipv6.conf.default.accept_ra" = 0;
      "net.ipv6.conf.all.accept_source_route" = 0;
      "net.ipv6.conf.default.accept_source_route" = 0;

      "net.ipv6.conf.all.forwarding" = 0;
      "net.ipv6.conf.default.forwarding" = 0;
      "net.ipv6.conf.lo.forwarding" = 0;

      "net.ipv6.neigh.default.gc_thresh1" = 1024;
      "net.ipv6.neigh.default.gc_thresh2" = 4096;
      "net.ipv6.neigh.default.gc_thresh3" = 8192;

      "net.bridge.bridge-nf-call-iptables" = 0;
      "net.bridge.bridge-nf-call-ip6tables" = 0;
      "net.bridge.bridge-nf-call-arptables" = 0;

      "net.netfilter.nf_conntrack_max" = nfConntrackMax;
      "net.nf_conntrack_max" = nfConntrackMax;

      "net.netfilter.nf_conntrack_tcp_timeout_established" = m.tcpEstablishedTimeout or 432000;
      "net.netfilter.nf_conntrack_tcp_timeout_time_wait" = 30;
      "net.netfilter.nf_conntrack_tcp_timeout_fin_wait" = 30;
      "net.netfilter.nf_conntrack_tcp_timeout_close_wait" = 30;

      "sunrpc.tcp_slot_table_entries" = clamp 64 256 (ramGiB / 4);
      "sunrpc.udp_slot_table_entries" = clamp 64 256 (ramGiB / 4);
      "fs.nfsd.max_connections" = clamp 256 65536 (ramGiB * 64);

      "fs.file-max" = fileMax;
      "fs.nr_open" = max 26214400 fileMax;

      "fs.aio-max-nr" = 1048576;
      "fs.inotify.max_user_instances" = inotifyInstances;
      "fs.inotify.max_user_watches" = inotifyWatches;
      "fs.suid_dumpable" = 0;

      "net.unix.max_dgram_qlen" = 256;
    };

  mkMemoryPolicy =
    {
      oomKillAllocatingTask ? false,
      overcommitMemory ? 1,
    }:
    {
      # overcommit：默认允许始终 overcommit，避免 Nix 构建 fork 时内存分配失败。
      "vm.overcommit_memory" = overcommitMemory;

      "vm.oom_kill_allocating_task" = if oomKillAllocatingTask then 1 else 0;
    };

  mkZramProfile =
    {
      memGiB ? null,
      cpuCores ? null,
    }:
    let
      small = memGiB != null && memGiB <= smallMemGiB;
      enoughCpu = cpuCores != null && cpuCores > 2;
      verySmall = memGiB != null && memGiB <= 2;
    in
    {
      algorithm = if small && enoughCpu then "zstd" else "lz4";
      priority = 5;
      memoryPercent = if small && !verySmall then 50 else 25;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };

  # 无 hardware 事实时的保守基线。叶子不能包 mkDefault：nixpkgs
  # config/sysctl.nix 的同名默认（如 fs.inotify.max_user_instances）也是
  # mkDefault，同优先级但值不同会直接 eval 冲突；普通赋值 (100) 天然压过它，
  # host/module 要覆盖时自己用 mkForce。
  mkDefaultSysctl = mkSysctl {
    bwMbps = 1000;
    rttMs = 50;
    memGiB = 1;
    cpuCores = 1;
    mode = "bal";
    cc = "bbr";
    qdisc = "fq";
  };
in
{
  inherit
    mkSysctl
    mkDefaultSysctl
    mkZramProfile
    mkMemoryPolicy
    ;
}
