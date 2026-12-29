{
  hostMeta,
  inputs,
  mylib,
  ...
}:
let
  ports = import ../../../../lib/meta/facts/infra-ports.nix;
  daguCoordinator = "${
    mylib.fleet.nodes."nixos-vps-dev".tailscale.ip
  }:${toString ports.daguCoordinatorPort}";
in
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
      nixos = {
        pack.enable = true;
        nix-unit.enable = true;
        secrets.enable = true;
      };
      system = {
        enable = true;
        disk.clean.enable = false;
      };
      shell = {
        interactive.enable = true;
        urls.enable = true;
        dev-env.enable = false;
        replace.enable = true;
        file-sync.enable = true;
      };
      media.images.enable = true;
      gpg.enable = true;
      linux-pkgs.enable = true;
      network.enable = true;
      yazi.enable = true;

      herdr-core = {
        settings.restore_screen = false;
        holdMemoryMax = "2400M";
        holdMemorySwapMax = "1G";
      };

      ssh-hosts = {
        enable = true;
        github.enable = true;
      };
    };

    mw = {
      db.migrate.enable = true;
      gateway.enable = true;
    };

    works = {
      crawler.enable = true;
      pwn.recon.enable = true;
      test.enable = true;
      cicd.enable = true;
      devops = {
        terraform = {
          enable = true;
        };
        ansible.enable = true;
      };
    };

    AI = {
      ocr.enable = true;

      claude.permissionMode = "yolo";

      deja.sync.peers = [
        "nixos-vps-dev"
        "macos-ws-mba"
        "hm-lightvela"
      ];

      mcp.httpServers = [
        "github"
        "context7"
      ];
      # coordinator 在 dev（fleet 派生的 tailnet IP）。
      dagu = {
        enable = true;
        role = "worker";
        worker = {
          coordinators = [ daguCoordinator ];
          id = hostMeta.hostName;
          labels.host = hostMeta.hostName;
        };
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

    langs = {
      pnpm.enable = true;
      cpp.runtime.enable = true;
      lua.runtime.enable = true;
      json.tools.enable = true;
      langs.format.enable = true;
      golang = {
        enable = true;
        # lsp.enable = false;
      };
      nix = {
        format.enable = true;
        lint.enable = true;
      };
      proto = {
        lint.enable = false;
        tools.enable = true;
      };
      python = {
        enable = true;
        # lsp.enable = false;
      };
      shell = {
        lint.enable = true;
        format.enable = true;
      };
      ts.enable = true;
      markdown = {
        enable = true;
        lsp.enable = false;
      };
    };

    zzz.enable = true;
  };
}
