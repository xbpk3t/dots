{
  config,
  hostMeta,
  inputs,
  mylib,
  pkgs,
  ...
}:
let
  tailnetIp = hostMeta.tailscale.ip;
in
{
  imports = [
    ../../../_base/nixos-vps/home.nix
  ]
  ++ map (p: inputs.import-tree (mylib.relativeToRoot p)) [
    "home/base"
    "home/nixos"
  ];

  modules = {
    infra = {
      baseline.tools.enable = true;
      k8s = {
        helm.enable = true;
        # lsp.enable = false;
      };
      cloud-platform.enable = true;
      tailscale-token.enable = true;
    };

    os = {
      nix-tools = {
        packaging.enable = true;
      };
      system.enable = true;
      http.clients.enable = true;
      shell-tools = {
        interactive.enable = true;
        urls.enable = true;
      };
      images-cli.tools.enable = true;
      diagram.graph.enable = true;
      disk = {
        tools.enable = true;
        clean.enable = false;
      };
      gpg.enable = true;
      linux-pkgs.enable = true;
      network.tools.enable = true;
      ssh.tools.enable = true;
      distrobox.enable = true;
      yazi.enable = true;
      fetch = {
        enable = true;
        driver = "microfetch";
      };

      helix.enable = true;

      herdr-core = {
        enable = true;
        settings.restore_screen = false;
        holdMemoryMax = "2400M";
        holdMemorySwapMax = "1G";
      };

      rex-server.enable = true;

      ssh-hosts = {
        enable = true;
        github.enable = true;
      };
      sys-mon.tools.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw = {
      db.tools.enable = true;
      db.migrate.enable = true;
      gateway.enable = true;
    };

    works = {
      crawler.enable = true;
      pwn.recon.enable = true;
      test.stress.enable = true;
      e2e.tools.enable = true;
      cicd.enable = true;
      devops = {
        git.enable = true;
        terraform = {
          enable = true;
          # lsp.enable = false;
        };
      };
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;

      dimcode.enable = true;

      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      pi.enable = true;
      skills.enable = true;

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
        web.enable = false;
        host = tailnetIp;
        port = 8081;
        schedulerPort = 8091;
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
        hostId = "nixos-vps-agt";
        memoryHigh = "1000M";
        memoryMax = "1500M";
      };

      dsh.enable = false;

      opencode = {
        enable = false;
        web = {
          enable = false;
          bindAddress = tailnetIp;
          port = 4096;
        };
      };

    };

    xdg.enable = true;

    langs = {
      cpp.runtime.enable = true;
      lua.runtime.enable = true;
      json.tools.enable = true;
      golang = {
        enable = true;
        # lsp.enable = false;
      };
      nix = {
        format.enable = true;
        lint.enable = true;
      };
      proto = {
        lint.enable = true;
        tools.enable = true;
      };
      python = {
        enable = true;
        # lsp.enable = false;
      };
      rust.enable = false;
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

  home.packages = [ pkgs.restic ];

  services.restic = {
    enable = true;
    backups.agt = {
      repository = "rclone:r2:agt-backup";
      passwordFile = config.sops.secrets.RESTIC_PASSWORD.path;
      paths = [
        "${config.home.homeDirectory}/Desktop"
        "${config.home.homeDirectory}/.claude"
        "${config.home.homeDirectory}/.codex"
        "${config.home.homeDirectory}/.config/opencode"
      ];
      # Archon SQLite 状态用 SQLite 在线备份 API 快照到 systemd 运行时目录，
      # 再交给 restic；避免直接复制 WAL 中的实时文件。
      backupPrepareCommand = ''
        if [ -f "${config.home.homeDirectory}/.archon/archon.db" ]; then
          ${pkgs.sqlite}/bin/sqlite3 -cmd ".timeout 5000" \
            "${config.home.homeDirectory}/.archon/archon.db" \
            ".backup '$RUNTIME_DIRECTORY/archon.db'"
        fi
      '';
      dynamicFilesFrom = ''
        if [ -f "$RUNTIME_DIRECTORY/archon.db" ]; then
          echo "$RUNTIME_DIRECTORY/archon.db"
        fi
      '';
      backupCleanupCommand = ''
        rm -f "$RUNTIME_DIRECTORY/archon.db"
      '';
      exclude = [
        ".git"
        "node_modules"
        "dist"
        "public"
        ".DS_Store"
      ];
      extraBackupArgs = [
        "--tag"
        "agt"
      ];
      timerConfig = {
        OnCalendar = "*-*-* 04:30:00";
        Persistent = true;
      };
      # HM restic 的 ssh-package 只用于拼 PATH；rclone backend 需要 rclone 可执行。
      ssh-package = pkgs.rclone;
    };
  };

  # HM restic 不设置 secret 顺序；sops-nix 先渲染 passwordFile。
  systemd.user.services.restic-backups-agt = {
    Unit = {
      After = [ "sops-nix.service" ];
      Wants = [ "sops-nix.service" ];
    };
  };

}
