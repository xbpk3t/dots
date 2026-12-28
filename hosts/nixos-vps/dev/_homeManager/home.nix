{
  hostMeta,
  ...
}:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    works.devops.git.cr.enable = false;
    os.herdr-core.settings.restore_screen = true;

    # dev 是 Dagu 唯一 server：UI + scheduler + coordinator 同进程。
    AI.dagu = {
      enable = true;
      role = "server";
      host = hostMeta.tailscale.ip;
      coordinator = {
        host = hostMeta.tailscale.ip;
        advertise = hostMeta.tailscale.ip;
      };
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
