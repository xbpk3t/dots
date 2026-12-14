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
    # server 是 curated cockpit：不整包 import home/base。
    "home/base/infra/cloud-platform/rclone.nix"
    "home/base/works/devops/ghui.nix"
    "home/base/works/devops/hunk.nix"
    "home/base/os/shell/herdr-core.nix"
    "home/base/os/shell/yazi.nix"
    "home/base/langs/lsp.nix"
    "home/base/os/shell/helix.nix"
    "home/base/AI/apm.nix"
    "home/base/AI/claude.nix"
    # claude.nix 会 mkDefault 打开 modules.AI.mcp.enable；单独 import agent
    # 文件的 host 必须同时 import mcp.nix 来声明该 option（见 mcp.nix 注释）。
    "home/base/AI/mcp.nix"
    "home/base/AI/skills.nix"
    "home/base/AI/dagu.nix"
  ];

  modules = {
    infra = {
      rclone.enable = false;
    };

    devops = {
      hunk.enable = false;
    };

    os = {
      helix.enable = true;

      herdr-core = {
        enable = true;
        settings.restore_screen = true;
      };

      ssh-hosts.enable = false;
    };

    AI = {
      apm.enable = true;
      claude.enable = true;
      skills.enable = true;
      dagu = {
        enable = true;
        # 只跑 scheduler；web UI 已关闭。
        web.enable = false;
        host = tailnetIp;
        port = 8081;
        schedulerPort = 8091;
      };
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
  home.sessionVariables.EDGE_NETWORK_EXTERNAL = "true";
}
