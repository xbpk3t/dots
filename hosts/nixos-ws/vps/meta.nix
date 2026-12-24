{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "26.05";

  comments = {
    lifecycle = "staging";
    online = false;
    owner = "lucas";
    hosting = {
      form = "vm";
      provider = "volcengine";
    };
  };

  tailscale = {
    role = "vps";
  };

  ssh = {
    host = "nixos-ws-vps";
  };

  deploy = {
    remoteBuild = false;
  };
}
