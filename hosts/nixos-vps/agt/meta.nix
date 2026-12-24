{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "26.05";

  comments = {
    lifecycle = "active";
    online = true;
    owner = "lucas";
    hosting = {
      form = "vm";
      provider = "tencent-cloud";
    };
    billing = {
      endDate = "2028-02-13";
    };
  };

  hardware = {
    cpuCores = 4;
    memGiB = 4;
    bwMbps = 6;
    rttMs = 30;
  };

  tailscale = {
    ip = "100.66.22.92";
    role = "vps";
  };

  publicIpv4 = "1.15.64.188";

  derper = {
    domain = "nva.lucc.dev";
    dnsKey = "nva";
    dnsComment = "Tailscale DERP (Shanghai, nixos-vps-agt)";
  };

  deploy = {
    remoteBuild = true;
    auto = true;
    hydraJob = true;
  };

  ssh.multiplex = true;
}
