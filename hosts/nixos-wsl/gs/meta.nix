{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "26.05";

  wsl.enable = true;

  comments = {
    lifecycle = "active";
    online = false;
    owner = "leke";
    hosting = {
      form = "vm";
    };
    notes = "公司机器";
  };
  tailscale = {
    ip = "100.95.55.36";
    role = "ws";
  };
}
