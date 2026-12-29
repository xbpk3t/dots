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
    AI = {
      claude.enable = true;

      # dev 是 Dagu 唯一 server：UI + scheduler + coordinator 同进程。
      # UI 只绑 127.0.0.1，由 dev Caddy 经 dagu 服务域名暴露；coordinator 走 tailnet。
      dagu = {
        enable = true;
        role = "server";
        allowedHosts = [ mylib.svc.services.dagu.domain ];
        coordinator = {
          host = hostMeta.tailscale.ip;
          advertise = hostMeta.tailscale.ip;
        };
      };
    };

    # dev 只跑服务：os 组默认全关，只显式保留服务/运维需要的几项。
    os = {
      enable = false;

      # dagu linux-cleanup 需要 task 与 ~/taskfile。
      build-tool.go-task.enable = true;
      # docker-cli 的 ~/.docker 配置；image/security 的开发工具不需要。
      container = {
        enable = true;
        image.enable = false;
        security.enable = false;
      };
      # ~/.cntr compose 栈（llm/rsshub/openlist）与 sops 渲染的 env。
      cntr.enable = true;
      network.http.enable = true;
      shell.completion.enable = false;
    };
  };

  # compose 服务通过 external edge 网络暴露给 dev 上的 host Caddy；
  # edge 网络由 cntr.nu 幂等创建。
}
