{ kernelTuning }:
let
  base = {
    bwMbps = 1000;
    rttMs = 30;
    cpuCores = 4;
  };
  sysctl = extra: kernelTuning.mkSysctl (base // extra);
  net = extra: sysctl ({ memGiB = 4; } // extra);
in
{
  testMemorySwappinessZramSmall = {
    expr =
      (sysctl {
        memGiB = 4;
        zramEnabled = true;
      })."vm.swappiness";
    expected = 100;
  };

  testMemorySwappinessZramLarge = {
    expr =
      (sysctl {
        memGiB = 16;
        zramEnabled = true;
      })."vm.swappiness";
    expected = 60;
  };

  testMemorySwappinessDiskSsd = {
    expr =
      (sysctl {
        memGiB = 4;
        zramEnabled = false;
        isSsd = true;
      })."vm.swappiness";
    expected = 60;
  };

  testMemorySwappinessDiskHdd = {
    expr =
      (sysctl {
        memGiB = 4;
        zramEnabled = false;
        isSsd = false;
      })."vm.swappiness";
    expected = 20;
  };

  testMemoryOomKillAllocatingTaskDefault = {
    expr = (kernelTuning.mkMemoryPolicy { })."vm.oom_kill_allocating_task";
    expected = 0;
  };

  testMemoryOomKillAllocatingTaskOptIn = {
    expr =
      (kernelTuning.mkMemoryPolicy {
        oomKillAllocatingTask = true;
      })."vm.oom_kill_allocating_task";
    expected = 1;
  };

  testMemoryOvercommitDefault = {
    expr = (kernelTuning.mkMemoryPolicy { })."vm.overcommit_memory";
    expected = 1;
  };

  testMemoryOvercommitOverride = {
    expr =
      (kernelTuning.mkMemoryPolicy {
        overcommitMemory = 0;
      })."vm.overcommit_memory";
    expected = 0;
  };

  testMemoryZramProfileSmall = {
    expr = kernelTuning.mkZramProfile {
      memGiB = 4;
      cpuCores = 4;
    };
    expected = {
      algorithm = "zstd";
      priority = 5;
      memoryPercent = 50;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };
  };

  testMemoryZramProfileTiny = {
    expr = kernelTuning.mkZramProfile {
      memGiB = 1;
      cpuCores = 1;
    };
    expected = {
      algorithm = "lz4";
      priority = 5;
      memoryPercent = 25;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };
  };

  testMemoryZramProfileTinyMultiCore = {
    expr = kernelTuning.mkZramProfile {
      memGiB = 1;
      cpuCores = 4;
    };
    expected = {
      algorithm = "zstd";
      priority = 5;
      memoryPercent = 25;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };
  };

  testMemoryZramProfileLarge = {
    expr = kernelTuning.mkZramProfile {
      memGiB = 16;
      cpuCores = 16;
    };
    expected = {
      algorithm = "lz4";
      priority = 5;
      memoryPercent = 25;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };
  };

  testMemoryZramProfileUnknown = {
    expr = kernelTuning.mkZramProfile { };
    expected = {
      algorithm = "lz4";
      priority = 5;
      memoryPercent = 25;
      memoryMax = 4 * 1024 * 1024 * 1024;
    };
  };

  testMemoryZramProfileAlgorithmBoundary = {
    expr = {
      at8 =
        (kernelTuning.mkZramProfile {
          memGiB = 8;
          cpuCores = 4;
        }).algorithm;
      at9 =
        (kernelTuning.mkZramProfile {
          memGiB = 9;
          cpuCores = 4;
        }).algorithm;
    };
    expected = {
      at8 = "zstd";
      at9 = "lz4";
    };
  };

  testMemoryZramProfileCoreGuard = {
    expr = {
      single =
        (kernelTuning.mkZramProfile {
          memGiB = 4;
          cpuCores = 1;
        }).algorithm;
      dual =
        (kernelTuning.mkZramProfile {
          memGiB = 4;
          cpuCores = 2;
        }).algorithm;
      quad =
        (kernelTuning.mkZramProfile {
          memGiB = 4;
          cpuCores = 4;
        }).algorithm;
    };
    expected = {
      single = "lz4";
      dual = "lz4";
      quad = "zstd";
    };
  };

  testNetworkBuffer1G = {
    expr =
      let
        s = net {
          bwMbps = 1000;
          rttMs = 30;
        };
      in
      {
        rmemMax = s."net.core.rmem_max";
        tcpRmem = s."net.ipv4.tcp_rmem";
      };
    expected = {
      rmemMax = 16777216;
      tcpRmem = "4096 131072 16777216";
    };
  };

  testNetworkBuffer10G = {
    expr =
      let
        s = net {
          bwMbps = 10000;
          rttMs = 30;
        };
      in
      {
        rmemMax = s."net.core.rmem_max";
        tcpRmem = s."net.ipv4.tcp_rmem";
      };
    expected = {
      rmemMax = 112500736;
      tcpRmem = "4096 262144 112500736";
    };
  };

  testNetworkModeBal10G = {
    expr =
      let
        s = net {
          bwMbps = 10000;
          rttMs = 30;
          mode = "bal";
        };
      in
      {
        rmemMax = s."net.core.rmem_max";
        backlog = s."net.core.netdev_max_backlog";
      };
    expected = {
      rmemMax = 75001856;
      backlog = 500000;
    };
  };

  testNetworkModeAggr10G = {
    expr =
      let
        s = net {
          bwMbps = 10000;
          rttMs = 30;
          mode = "aggr";
        };
      in
      {
        rmemMax = s."net.core.rmem_max";
        backlog = s."net.core.netdev_max_backlog";
      };
    expected = {
      rmemMax = 150003712;
      backlog = 1000000;
    };
  };

  testNetworkBdpCap = {
    expr =
      (net {
        bwMbps = 10000;
        rttMs = 200;
      })."net.core.rmem_max";
    expected = 343597383;
  };

  testNetworkConntrackClamp = {
    expr = {
      floor = (net { memGiB = 4; })."net.netfilter.nf_conntrack_max";
      scale = (net { memGiB = 64; })."net.netfilter.nf_conntrack_max";
      cap = (net { memGiB = 256; })."net.netfilter.nf_conntrack_max";
    };
    expected = {
      floor = 262144;
      scale = 1048576;
      cap = 4194304;
    };
  };

  testNetworkSteadyConntrack = {
    expr =
      let
        s = net { mode = "steady"; };
      in
      {
        max = s."net.netfilter.nf_conntrack_max";
        timeout = s."net.netfilter.nf_conntrack_tcp_timeout_established";
      };
    expected = {
      max = 65536;
      timeout = 86400;
    };
  };

  testNetworkBufferLowBandwidth = {
    expr =
      let
        s = net {
          bwMbps = 500;
          rttMs = 30;
        };
      in
      {
        rmemMax = s."net.core.rmem_max";
        tcpRmem = s."net.ipv4.tcp_rmem";
      };
    expected = {
      rmemMax = 5627904;
      tcpRmem = "4096 131072 5627904";
    };
  };

  testNetworkCpuScaling = {
    expr =
      let
        s4 = sysctl {
          memGiB = 4;
          cpuCores = 4;
        };
        s32 = sysctl {
          memGiB = 4;
          cpuCores = 32;
        };
      in
      {
        numa4 = s4."kernel.numa_balancing";
        numa32 = s32."kernel.numa_balancing";
        somaxconn4 = s4."net.core.somaxconn";
        somaxconn32 = s32."net.core.somaxconn";
        synBacklog4 = s4."net.ipv4.tcp_max_syn_backlog";
        synBacklog32 = s32."net.ipv4.tcp_max_syn_backlog";
      };
    expected = {
      numa4 = 0;
      numa32 = 1;
      somaxconn4 = 4096;
      somaxconn32 = 16384;
      synBacklog4 = 8192;
      synBacklog32 = 32768;
    };
  };

  testNetworkUnknownModeRejected = {
    expr = (builtins.tryEval (net { mode = "typo"; })."net.core.netdev_max_backlog").success;
    expected = false;
  };
}
