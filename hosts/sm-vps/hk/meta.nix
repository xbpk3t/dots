{
  kind = "sm";
  system = "x86_64-linux";
  stateVersion = "24.11";

  tailscale = {
    role = "vps";
  };

  comments = {
    lifecycle = "retired";
    online = false;
    owner = "lucas";
    hosting = {
      form = "vm";
      provider = "tencent";
    };
  };

  hardware = {
    cpuCores = 4;
    memGiB = 4;
    bwMbps = 6;
    rttMs = 30;
  };

  deploy = {
    remoteBuild = true;
    auto = false;
  };

  ssh = {
    host = "103.79.184.82";
    user = "luck";
    opts = [
      "-o"
      "ServerAliveInterval=30"
      "-o"
      "ServerAliveCountMax=20"
    ];
  };
}
