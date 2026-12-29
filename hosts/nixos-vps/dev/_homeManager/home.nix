{
  hostMeta,
  ...
}:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    works = {
      devops.git.cr.enable = false;
      crawler.enable = false;
    };
    langs.pnpm.enable = false;
    os = {
      gpg.enable = false;
      linux-pkgs.enable = false;
      nixos.nix-unit.enable = false;
      nvim.enable = false;
      herdr-app.enable = false;
      ssh-hosts.enable = false;
      stray-bins.enable = false;
      yazi.enable = false;

      herdr-core.settings.restore_screen = true;
    };

    # dev 是 Dagu 唯一 server：UI + scheduler + coordinator 同进程。
    # UI 只绑 127.0.0.1，由 dev Caddy 经 dagu.lucc.dev 暴露；coordinator 走 tailnet。
    AI.dagu = {
      enable = true;
      role = "server";
      allowedHosts = [ "dagu.lucc.dev" ];
      coordinator = {
        host = hostMeta.tailscale.ip;
        advertise = hostMeta.tailscale.ip;
      };
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
