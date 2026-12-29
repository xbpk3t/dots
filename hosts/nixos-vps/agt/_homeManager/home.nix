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
    (inputs.import-tree (mylib.relativeToRoot "home/nixos"))
  ];

  modules = {
    mw.enable = true;
    works.enable = true;
    langs = {
      enable = true;
      rust.enable = false;
    };

    infra = {
      k8s.helm.enable = true;
      cloud-platform.enable = true;
    };

    os = {
      enable = true;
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
      apm.enable = true;
      claude.enable = true;
      pi.enable = true;
      skills.enable = true;
      ocr.enable = true;

      deja = {
        enable = true;
        sync.peers = [
          "nixos-vps-dev"
          "macos-ws-mba"
          "hm-lightvela"
        ];
      };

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
        enable = true;
        serve.publicUrl = "https://archon.lucc.dev";
        hostId = hostMeta.hostName;
        memoryHigh = "1000M";
        memoryMax = "1500M";
      };
    };

    xdg.enable = true;
    zzz.enable = true;
  };
}
