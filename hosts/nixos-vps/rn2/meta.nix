let
  ip = "192.236.224.187";
in
{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "26.05";

  comments = {
    lifecycle = "active";
    online = true;
    owner = "zjc";
    hosting = {
      form = "vm";
      provider = "racknerd";
    };
    billing = {
      endDate = "2027-11-24";
    };
    notes = "zjc买的 racknerd机器（LA DC03），托管给我。我作为 fallback 的fq机器来用。本机器只跑几个必要service，所以连hm都不引入（只引入nixos）。";
  };

  hardware = {
    cpuCores = 1;
    memGiB = 1;
    bwMbps = 1000;
    rttMs = 150;
  };

  tailscale = {
    ip = "100.113.219.86";
    role = "vps";
  };
  publicIpv4 = ip;

  deploy = {
    # 1 vCPU / 1 GiB: never build closures on the target.
    remoteBuild = false;
    auto = true;
    hydraJob = true;
  };

  singbox = {
    label = "LA-RN2";
    hy2 = {
      domain = "hy2-nixos-vps-rn2.lucc.dev";
    };
    vmessWs = {
      domain = "vmess-nixos-vps-rn2.lucc.dev";
    };
    tuic = {
      domain = "tuic-nixos-vps-rn2.lucc.dev";
    };
    anytls = {
      domain = "anytls-nixos-vps-rn2.lucc.dev";
    };
  };
}
