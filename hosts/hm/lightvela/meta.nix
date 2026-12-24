{
  kind = "home";
  system = "x86_64-linux";
  stateVersion = "26.05";

  comments = {
    lifecycle = "active";
    online = true;
    owner = "tencent-lightvela";
    hosting = {
      form = "pa";
      provider = "tencent";
    };
    billing = {
      endDate = "2027-02-20";
    };
    notes = "腾讯云托管的 Vela 工作台。";
  };

  deploy = {
    driver = "ansible-hm";
    auto = false;
  };

  tailscale = {
    ip = "100.119.114.58";
    role = "vps";
    # 平台预注册的 tailnet 设备名，与 fleet 路径派生的 hm-lightvela 不同。
    # terranix/ACL 按这个名字索引设备。
    hostname = "hermes-wb";
  };

  # 平台只授权 root（hermes-workbench-client），不是 fleet 全局身份 luck。
  # ssh.nix 生成 fleet SSH config 时按这个字段选登录用户。
  # ssh.host 用 tailnet 设备名（MagicDNS），平台 reset 换 IP 时不用改 meta。
  ssh.user = "root";
  ssh.host = "hermes-wb";
}
