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
        # 旧 agt 未启用 langs.lsp，helm-ls 不随 lsp 聚合安装；保持 helm 包只装 helm 本体。
        lsp.enable = false;
      };
      cloud-platform = {
        cloudflare.enable = true;
        rclone.enable = true;
      };
      tailscale-token.enable = true;
    };

    os = {
      nix-tools = {
        format.enable = true;
        lint.enable = true;
        # 旧 agt 未启用 langs.lsp；nil/nixd 经 lsp 聚合不会安装。
        lsp.enable = false;
        packaging.enable = true;
      };
      system = {
        archive.enable = true;
        disk.enable = true;
        cli.enable = true;
      };
      http.clients.enable = true;
      shell-tools = {
        lint.enable = true;
        format.enable = true;
        interactive.enable = true;
        urls.enable = true;
      };
      images-cli.tools.enable = true;
      diagram.graph.enable = true;
      disk = {
        tools.enable = true;
        linux.enable = true;
        clean.enable = false;
      };
      BPF.enable = true;
      gpg.enable = true;
      network.tools.enable = true;
      ssh.tools.enable = true;
      android.enable = false;
      distrobox.enable = true;
      yazi.enable = true;
      fetch = {
        enable = true;
        driver = "microfetch";
      };

      helix.enable = true;

      herdr-core = {
        enable = true;
        # 4G 机器：不在重启后自动恢复屏幕/重任务，避免再次进入内存压力循环。
        settings.restore_screen = false;
      };

      ssh-hosts = {
        enable = true;
        github.enable = true;
      };
      sys-mon.tools.enable = true;
      taskfile = {
        runner.enable = true;
        make.enable = true;
      };
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw = {
      db.tools.enable = true;
      gateway.caddy.enable = true;
      gateway.grpc.enable = true;
    };

    works = {
      crawler.enable = true;
      pwn.recon.enable = true;
      test.stress.enable = true;
      e2e.tools.enable = true;
      cicd = {
        pre-commit = {
          runner.enable = true;
          formatter.enable = true;
        };
        code-quality.tools.enable = true;
        gh-actions.lint.enable = true;
        fluxcd.tools.enable = true;
      };
      devops = {
        git = {
          gh-extensions.enable = true;
          tui.enable = true;
          worktree.enable = true;
          extras.enable = true;
          commit.enable = true;
          security.enable = true;
          stats.enable = true;
          forge.enable = true;
          tuicr.enable = true;
        };
        terraform = {
          # 旧 agt 未启用 langs.lsp；terraform-ls 不随 lsp 聚合安装。
          lsp.enable = false;
          opentofu.enable = true;
          terranix.enable = true;
          terramate.enable = true;
          lint.enable = true;
          ansible.enable = true;
        };
      };
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;

      # Dim alpha：nix 管二进制 + model.json（复用同一份 globals gateway）。
      # 权限 commandRules / 全量 MCP / hooks / schedule 在 SQLite 里，理由见
      # home/base/ai/dimcode.nix 底部注释。
      dimcode.enable = true;

      # agt 是无人值守 agent 机：开 bypassPermissions，不再逐条确认。
      # 风险边界：sudo 仍需密码（无法提权），restic 每日备份 Desktop + agent state。
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      skills.enable = true;

      # 聚合机：定时从三台开发机拉取已索引会话；其余机器只需装 deja。
      deja = {
        enable = true;
        sync.peers = [
          "nixos-vps-dev"
          "macos-ws-mba"
          "hm-lightvela"
        ];
      };

      # 4G agent：把本地 stdio MCP 换成 hosted HTTP，保留工具但省掉
      # ~214M/会话的本地进程。默认仍是 stdio，其他 host 不受影响。
      # magpie-web-search 在 mcp.nix 里本来就是远端 HTTP，不需要 opt in。
      mcp.httpServers = [
        "github"
        "context7"
      ];
      dagu = {
        enable = true;
        # 只跑 scheduler；web UI 已关闭。
        web.enable = false;
        host = tailnetIp;
        port = 8081;
        schedulerPort = 8091;
        # 4G 机器：DAG 步骤是 scheduler 的子进程，同样受这个 service cgroup
        # 限制；scheduler 自身稳态约 127M，但 claude -p / wiki:digest 等步骤
        # 可达数百 MB。上限按步骤峰值给，而不是只按 scheduler 稳态。
        memoryHigh = "1000M";
        memoryMax = "1500M";
      };

      dsh.enable = false;

      # opencli-browser（Xvfb/chromium-agent/x11vnc）已按 B 方案移除：
      # 4G 内存跑不动 browser + 并行 digest，浏览器相关 DAG 迁到 macos-ws-mba。
      # 模块文件保留在 git 历史/未来 headless 需求时再恢复。

      # opencode CLI 保留；web UI 已关闭。bind/port 保留，方便以后恢复。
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
      langs.cli.enable = true;
      golang = {
        enable = true;
        gotools.enable = true;
        scaffolding.enable = true;
        lsp.enable = false;
      };
      python = {
        enable = true;
        lsp.enable = false;
      };
      # NOTE(size-gate): rust 工具链当前 deny（独占 ~1.5 GiB，见
      # taskfile/nix/size-budgets.yaml）。要写 Rust 用 `nix develop` 的 devShell。
      rust.enable = false;
      ts = {
        enable = true;
        lsp.enable = false;
      };
      markdown = {
        enable = true;
        lsp.enable = false;
      };
    };

    zzz.enable = true;
  };

  # herdr 会话组的内存硬上限（LUC-562）。
  #
  # herdr-core 用 `systemd-run --user --unit=hc-hold-<hash>` 起会话组，unit 名
  # 带哈希，没法按全名写 drop-in；systemd 支持「名字前缀」drop-in
  # （hc-hold-.service.d 覆盖所有同前缀单元），对 transient unit 实测生效。
  #
  # 只给 memory.max，不给 memory.high：high 是节流阀，page cache 也计入
  # memory.current，设低了会让整组在空闲时也恒定回收抖动（LUC-562 实测开机
  # 23 分钟 high 事件 1.7 万次、oom_kill 为 0，整机假死只能 reboot）。
  # 超 max 时内核在组内 OOM kill 最大的进程，也就是会话自己；herdr-core
  # 是另一个 cgroup，不受影响，能继续回收/重开会话。
  xdg.configFile."systemd/user/hc-hold-.service.d/memory.conf".text = ''
    # 由 hosts/nixos-vps/agt/_homeManager/home.nix 生成，请勿手改。
    [Service]
    MemoryMax=2400M
    MemorySwapMax=1G
  '';

  # Restic 备份：Desktop + agent state → R2。
  # 用 HM services.restic（生成 restic-backups-agt.service/timer）；本地只补
  # HM 模块不覆盖的两点：rclone PATH 和 sops-nix 启动顺序。
  #
  # 迁移后旧 unit 可能仍 enabled：在 host 上
  #   systemctl --user disable --now restic-backup.timer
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

  # NOTE(agt proxy 2026-11-16)：刻意不在这里全局注入 HTTP(S)_PROXY。
  # 历史：这坨是从 main 合并进来的 workaround；现在 mihomo TUN 已在系统层接管流量，
  # 且 mihomo-client 已把 Meta 加进 firewall.trustedInterfaces，解决了 TUN 回包被 DROP
  # 导致的 direct 超时。全局 proxy env 反而会和 fake-IP 打架（curl 的 NO_PROXY 认
  # 198.18.0.0/16，reqwest/atuin 不认），曾导致 atuin 5s connect timeout。
  # 结论：默认让 TUN 透明代理；个别工具确实需要 mixed-port 时，用该工具自己的
  # wrapper/alias 局部设置，不要污染整个 shell。容器/构建若需代理，也应在对应命令
  # 或 daemon 配置里显式传，而不是依赖 home.sessionVariables。
}
