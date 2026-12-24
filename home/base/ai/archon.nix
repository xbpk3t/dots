{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.archon;
  homeDir = config.home.homeDirectory;
  checkout = "${homeDir}/Desktop/dots";
  sdlcRepo = "github.com/xbpk3t/dots";

  # wake job 会继续暂停的 run、拉起触发后的流程；launchd/systemd 默认 PATH 很窄，
  # 需要和交互式 shell 一样能找到 task/claude/gh/bun/uv 等（同 dagu.nix 的 schedulerPath）。
  wakePath = lib.concatStringsSep ":" (
    [
      "${config.home.profileDirectory}/bin"
      "${homeDir}/.nix-profile/bin"
      "${homeDir}/go/bin"
      "${homeDir}/.bun/bin"
      "${homeDir}/.local/bin"
      "${config.programs.pnpm.pnpmHome}/bin"
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ "/opt/homebrew/bin" ]
    ++ [
      "/run/current-system/sw/bin"
      "/usr/local/bin"
      "/usr/bin"
      "/bin"
      "/usr/sbin"
      "/sbin"
    ]
  );

  # Archon 是 continuation host：`workflow wake --watch` 轮询触发源并继续 paused run。
  # 用常驻 user service 跑它（不是 `serve`），webhook/web UI 需要时再手动 serve。
  wakeScript = pkgs.writeShellApplication {
    name = "archon-wake";
    excludeShellChecks = [
      "SC1090"
      "SC1091"
    ];
    text = ''
      export PATH=${wakePath}
      export ARCHON_TELEMETRY_DISABLED=1
      # hm-session-vars.sh 会无条件展开未定义变量；systemd/launchd 环境很窄。
      set +u
      source ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
      set -u
      exec ${pkgs.archon}/bin/archon workflow wake --watch
    '';
  };

  # 上游 merged worktree 清理；旧 quick-installer 的 timer 在 #421 已清掉，改由 HM 托管。
  cleanupScript = pkgs.writeShellApplication {
    name = "archon-cleanup";
    runtimeInputs = [
      pkgs.archon
      pkgs.git
    ];
    text = ''
      export ARCHON_TELEMETRY_DISABLED=1
      exec archon isolation cleanup --merged
    '';
  };

  # 机器级状态不能静态写进 Nix：project 注册在 SQLite；build-after-answer binding
  # 含每个 ARCHON_HOME 随机生成的 runAsUserId，以及 hostId/cwd。activation 幂等补齐。
  initScript = pkgs.writeShellApplication {
    name = "archon-init";
    runtimeInputs = [
      pkgs.archon
      pkgs.coreutils
      pkgs.diffutils
      pkgs.git
    ];
    text = ''
      if [ ! -d ${lib.escapeShellArg checkout} ]; then
        exit 0
      fi

      if ! err=$(archon project add --path ${lib.escapeShellArg checkout} --name dots 2>&1 >/dev/null); then
        echo "archon-init: project add failed: $err" >&2
      fi

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      if ! err=$(archon pack bindings sdlc \
        --repo ${lib.escapeShellArg sdlcRepo} \
        --cwd ${lib.escapeShellArg checkout} \
        --only build-after-answer \
        --out "$tmp" 2>&1 >/dev/null); then
        echo "archon-init: pack bindings failed: $err" >&2
        exit 0
      fi

      src=""
      for f in "$tmp"/*.json; do
        if [ -f "$f" ]; then
          src="$f"
          break
        fi
      done
      if [ -n "$src" ]; then
        dst="$HOME/.archon/triggers/$(basename "$src")"
        if [ ! -f "$dst" ] || ! cmp -s "$src" "$dst"; then
          if ! err=$(archon trigger add "$src" 2>&1 >/dev/null); then
            echo "archon-init: trigger add failed: $err" >&2
          fi
        fi
      fi
    '';
  };

  # plugin 必须落进 ~/.archon/plugins 的固定位置：forge 由扫描目录发现，
  # maintained provider 还要求 installed/.../receipt.json（release binary 只认 receipt）。
  pluginFiles = {
    ".archon/plugins/archon-forge-github" = {
      force = true;
      source = "${pkgs.archon}/libexec/archon/archon-forge-github";
    };
    ".archon/plugins/archon-provider-claude" = {
      force = true;
      source = "${pkgs.archon}/libexec/archon/archon-provider-claude";
    };
    ".archon/plugins/installed/coleam00/Archon/plugins/forge-github/receipt.json" = {
      force = true;
      source = "${pkgs.archon.pluginReceipts}/forge-github.json";
    };
    ".archon/plugins/installed/coleam00/Archon/plugins/provider-claude/receipt.json" = {
      force = true;
      source = "${pkgs.archon.pluginReceipts}/provider-claude.json";
    };
  };
in
{
  options.modules.AI.archon = with lib; {
    enable = mkEnableOption "Archon workflow engine (CLI + bundled plugins + wake service)";

    memoryHigh = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryHigh for the archon-wake service (e.g. \"1000M\").";
    };

    memoryMax = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryMax for the archon-wake service (e.g. \"1500M\").";
    };

    concurrency.resources = mkOption {
      type = types.attrsOf types.ints.positive;
      default = {
        "sdlc:github.com/xbpk3t/dots:build" = 1;
        "sdlc:github.com/xbpk3t/dots:intake" = 1;
      };
      description = ''
        Global Archon concurrency.resources limits written to ~/.archon/config.yaml.
        The repo-level .archon/config.yaml schema has no concurrency field.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home = {
        packages = [
          pkgs.archon
          initScript
        ];

        # 固定关闭匿名 telemetry（更新检查无 opt-out，保留）。
        sessionVariables.ARCHON_TELEMETRY_DISABLED = "1";

        # ~/.archon/config.yaml 由 HM 托管（全局 concurrency）；模型 tiers 在
        # repo 的 .archon/config.yaml（项目级，跨 host 共享）。
        # 托管后 archon capacity set / ai tier set / setup 写配置会失败，改走 Nix。
        file = pluginFiles // {
          ".archon/config.yaml" = {
            force = true;
            source = (pkgs.formats.yaml { }).generate "archon-config" {
              concurrency = {
                resources = cfg.concurrency.resources;
              };
            };
          };
        };

        # project 注册 + trigger binding 需要调 archon CLI 写 ~/.archon 状态。
        activation.archonInit = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${lib.getExe initScript}
        '';
      };
    })

    (lib.mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user = {
        services.archon-wake = {
          Unit = {
            Description = "Archon wake (continue paused runs and observe triggers)";
            # 入口脚本 source hm-session-vars.sh，secret 文件由 sops-nix 生成。
            After = [ "sops-nix.service" ];
          };
          Service = {
            ExecStart = lib.getExe wakeScript;
            Restart = "always";
            RestartSec = 10;
            WorkingDirectory = homeDir;
            Environment = [ "HOME=${homeDir}" ];
            # wake 每 5s 往 stdout 打一行进度（0 continuation(s) accepted），CLI 没有
            # 日志级别开关；LogFilterPatterns 只支持 system service，不支持 user unit。
            # 丢弃 stdout，stderr 错误仍进 journal。
            StandardOutput = "null";
            StandardError = "journal";
          }
          // lib.optionalAttrs (cfg.memoryHigh != null) { MemoryHigh = cfg.memoryHigh; }
          // lib.optionalAttrs (cfg.memoryMax != null) { MemoryMax = cfg.memoryMax; };
          Install.WantedBy = [ "default.target" ];
        };

        services.archon-cleanup = {
          Unit.Description = "Archon: remove merged worktrees";
          Service = {
            Type = "oneshot";
            ExecStart = lib.getExe cleanupScript;
            WorkingDirectory = homeDir;
            Environment = [ "HOME=${homeDir}" ];
          };
        };

        timers.archon-cleanup = {
          Unit.Description = "Archon merged-worktree cleanup every 6 hours";
          Timer = {
            OnBootSec = "5min";
            OnUnitActiveSec = "6h";
            Persistent = true;
          };
          Install.WantedBy = [ "timers.target" ];
        };
      };
    })

    (lib.mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isDarwin) {
      launchd.agents = {
        archon-wake = {
          enable = true;
          domain = "user";
          config = {
            Label = "local.archon.wake";
            ProgramArguments = [ (lib.getExe wakeScript) ];
            RunAtLoad = true;
            KeepAlive = true;
            ThrottleInterval = 10;
            WorkingDirectory = homeDir;
            StandardOutPath = "/dev/null";
            StandardErrorPath = "${homeDir}/Library/Logs/archon-wake.log";
            EnvironmentVariables.HOME = homeDir;
          };
        };

        archon-cleanup = {
          enable = true;
          domain = "user";
          config = {
            Label = "local.archon.cleanup";
            ProgramArguments = [ (lib.getExe cleanupScript) ];
            StartInterval = 21600;
            RunAtLoad = true;
            ProcessType = "Background";
            WorkingDirectory = homeDir;
            StandardOutPath = "${homeDir}/Library/Logs/archon-cleanup.log";
            StandardErrorPath = "${homeDir}/Library/Logs/archon-cleanup.log";
            EnvironmentVariables.HOME = homeDir;
          };
        };
      };
    })
  ];
}
