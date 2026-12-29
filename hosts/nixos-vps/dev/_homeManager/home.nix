{
  hostMeta,
  inputs,
  mylib,
  ...
}:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
  ];

  modules = {
    mw.enable = true;
    works = {
      enable = true;
      devops.git.cr.enable = false;
      crawler.enable = false;
    };
    langs = {
      enable = true;
      rust.enable = false;
      pnpm.enable = false;
    };

    os = {
      enable = true;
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

    AI = {
      apm.enable = true;
      claude.enable = true;
      pi.enable = true;
      skills.enable = true;
      deja.enable = true;

      # dev 是 Dagu 唯一 server：UI + scheduler + coordinator 同进程。
      # UI 只绑 127.0.0.1，由 dev Caddy 经 dagu.lucc.dev 暴露；coordinator 走 tailnet。
      dagu = {
        enable = true;
        role = "server";
        allowedHosts = [ "dagu.lucc.dev" ];
        coordinator = {
          host = hostMeta.tailscale.ip;
          advertise = hostMeta.tailscale.ip;
        };
      };
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
