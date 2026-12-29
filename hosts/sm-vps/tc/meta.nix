{
  kind = "sm";
  system = "x86_64-linux";
  stateVersion = "24.11";

  comments = {
    lifecycle = "retired";
    online = false;
    owner = "lucas";
    hosting = {
      form = "vm";
      provider = "tencent";
    };
    notes = "sm 轨 retired eval 夹具/模板。";
  };

  hardware = {
    cpuCores = 4;
    memGiB = 4;
    bwMbps = 6;
    # 跨境链路实测约 207ms（见下方 ssh opts 的注释）。hardware.rttMs 会进
    # lib/kernel-tuning.nix 的 BDP 计算（buffer ≈ bw × rtt × 125）；写 30 会低估
    # 链路缓冲需求。用实测值，别填机房内 RTT。
    rttMs = 207;
  };

  tailscale = {
    role = "vps";
  };

  publicIpv4 = "43.156.103.43";

  deploy = {
    remoteBuild = true;
    auto = false;
  };

  # bootstrap 后 SSH 目标：luck + 公网 IP（root 密码登录仅用于首次建用户）。
  # opts 直连（无 ProxyJump）；跨境链路（~207ms RTT）+ 真机 remote build 耗时长，
  # 加 ServerAlive 防 nix-daemon 构建期间 SSH 超时断连（Phase 8 实测坑）。
  ssh = {
    host = "43.156.103.43";
    user = "luck";
    opts = [
      "-o"
      "ServerAliveInterval=30"
      "-o"
      "ServerAliveCountMax=20"
    ];
  };
}
