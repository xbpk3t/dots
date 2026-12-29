{
  kind = "darwin";
  system = "aarch64-darwin";
  stateVersion = "24.11";

  comments = {
    lifecycle = "active";
    online = true;
    owner = "lucas";
    hosting = {
      form = "physical";
    };
    notes = "我日常使用的 workstation 机器";
  };

  tailscale = {
    ip = "100.87.216.84";
    role = "ws";
  };

  ssh = {
    # tailnet 内 TOFU 可接受；host key 真变了仍会报错。
    opts = [
      "-o"
      "StrictHostKeyChecking=accept-new"
    ];
    user = "luck";
  };
}
