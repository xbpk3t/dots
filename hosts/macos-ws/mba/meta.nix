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

  deploy = {
    remoteBuild = true;
    auto = false;
    # 本机 localhost 激活成功后 deploy-rs 的 confirmation waiter 偶发超时，
    # 会误判失败并回滚；本机部署关闭 magic rollback。
    magicRollback = false;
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
