{
  hostMeta,
  mylib,
  ...
}:
let
  tailnetIp = hostMeta.tailscale.ip;
in
{
  imports = [
    ../../../_base/nixos-vps/home.nix
  ]
  ++ map mylib.relativeToRoot [
    "home/base/os/shell/herdr-core.nix"
    "home/base/os/shell/rex/default.nix"
    "home/base/os/shell/yazi.nix"
    "home/base/langs/lsp.nix"
    "home/base/os/shell/helix.nix"
    "home/base/ai/apm.nix"
    "home/base/ai/claude.nix"
    "home/base/ai/pi.nix"
    "home/base/ai/deja.nix"
    "home/base/ai/skills.nix"
    "home/base/ai/dagu.nix"
    "home/base/ai/archon.nix"
    "home/base/os/docker/cntr.nix"
    "home/base/os/docker/lazydocker.nix"
    "home/base/os/journalctl.nix"
    "home/base/os/taskfile.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/lazygit.nix"
    "home/base/works/devops/worktrunk.nix"
    "home/base/works/devops/gitlab.nix"
  ];

  modules = {
    mw.db.tools.enable = true;

    works.devops.git = {
      enable = true;
      tuicr.enable = false;
    };

    os = {
      helix.enable = true;
      sys-mon.tools.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;

      herdr-core = {
        enable = true;
        settings.restore_screen = true;
      };

      rex-server.enable = true;

      ssh-hosts.enable = false;
    };

    AI = {
      apm.enable = true;
      claude.enable = true;
      pi.enable = true;
      deja.enable = true;
      skills.enable = true;
      dagu = {
        enable = true;
        web.enable = false;
        host = tailnetIp;
        port = 8081;
        schedulerPort = 8091;
      };
      archon = {
        cli.enable = true;
        serve = {
          enable = true;
          publicUrl = "https://archon.lucc.dev";
        };
        database = {
          enable = true;
          host = "127.0.0.1";
        };
        hostId = "nixos-vps-dev";
      };
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
