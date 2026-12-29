{
  hostMeta,
  inputs,
  mylib,
  ...
}:
{
  imports = [
    ../../_base/home.nix
    (inputs.import-tree (mylib.relativeToRoot "home/nixos"))
  ];

  modules = {
    infra = {
      k8s.helm.enable = true;
      cloud-platform.enable = true;
    };

    os = {
      system.disk.clean.enable = false;
      shell.dev-env.enable = false;
      herdr-app.enable = false;
      nvim.enable = false;
      stray-bins.enable = false;

      herdr-core = {
        settings.restore_screen = false;
        holdMemoryMax = "2400M";
        holdMemorySwapMax = "1G";
      };
    };

    AI = {
      ocr.enable = true;

      deja.sync.peers = [
        "nixos-vps-dev"
        "macos-ws-mba"
        "hm-lightvela"
      ];

      mcp.httpServers = [
        "github"
        "context7"
      ];
      dagu = {
        enable = true;
        role = "worker";
        memoryHigh = "1000M";
        memoryMax = "1500M";
      };
      # Archon 4G 机器同 dagu 限制：serve/cgroup 内含 panel 与节点子进程。
      archon = {
        cli.enable = true;
        serve = {
          enable = true;
          publicUrl = "https://archon.lucc.dev";
        };
        hostId = hostMeta.hostName;
        memoryHigh = "1000M";
        memoryMax = "1500M";
      };
    };

    xdg.enable = true;
    zzz.enable = true;
  };
}
