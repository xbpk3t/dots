{
  config,
  inputs,
  mylib,
  pkgs,
  ...
}:
{
  imports = [
    ../../_base/home.nix
  ]
  ++ [ (inputs.import-tree (mylib.relativeToRoot "home/nixos")) ];

  modules = {
    infra = {
      k8s = {
        helm.enable = true;
      };
      cloud-platform = {
        enable = true;
        tailscale-token.enable = true;
      };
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
      distrobox.enable = true;
      yazi.enable = true;
      fetch = {
        enable = true;
        driver = "microfetch";
      };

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

      dimcode.enable = true;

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
      # coordinator 在 dev（hosts/nixos-vps/dev/meta.nix 的 tailnet IP）。
      dagu = {
        enable = true;
        role = "worker";
        worker = {
          coordinators = [ "100.101.189.7:50055" ];
          id = "nixos-vps-agt";
          labels.host = "nixos-vps-agt";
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
        hostId = "nixos-vps-agt";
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
