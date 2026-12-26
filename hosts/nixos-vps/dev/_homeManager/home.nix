{
  ...
}:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    works.devops.git.tuicr.enable = false;
    os.herdr-core.settings.restore_screen = true;
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
