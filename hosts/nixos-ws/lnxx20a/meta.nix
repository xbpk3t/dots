{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "26.05";

  comments = {
    lifecycle = "staging";
    online = false;
    owner = "lucas";
    hosting = {
      form = "physical";
    };
  };

  tailscale = {
    role = "ws";
  };

  ssh = {
    host = "nixos-ws-lnxx20a";
  };

  users.test = { };
}
