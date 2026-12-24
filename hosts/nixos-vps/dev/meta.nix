{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "24.11";

  comments = {
    lifecycle = "active";
    online = true;
    owner = "lucas";
    hosting = {
      form = "vm";
      provider = "racknerd";
    };
    billing = {
      endDate = null;
      autoRenew = true;
    };
    notes = "长期续费的 racknerd 机器（LA DC03），作为建站机使用，顺便也作为 fallback 的线路机。";
  };

  hardware = {
    cpuCores = 5;
    memGiB = 6;
    bwMbps = 800;
    rttMs = 150;
  };

  tailscale = {
    ip = "100.101.189.7";
    role = "vps";
  };

  publicIpv4 = "192.129.183.26";

  deploy = {
    remoteBuild = true;
    auto = true;
    hydraJob = true;
  };

  nezha.hub = true;

  singbox = {
    label = "LA-RN";
    hy2 = {
      domain = "hy2-nixos-vps-dev.lucc.dev";
    };
    vmessWs = {
      domain = "vmess-nixos-vps-dev.lucc.dev";
    };
    tuic = {
      domain = "tuic-nixos-vps-dev.lucc.dev";
    };
    anytls = {
      domain = "anytls-nixos-vps-dev.lucc.dev";
    };
  };
}
