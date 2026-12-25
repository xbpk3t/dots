{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.archon;
  infraPorts = import ../../../lib/meta/facts/infra-ports.nix;
  homeDir = config.home.homeDirectory;
  checkout = "${homeDir}/Desktop/dots";
  sdlcRepo = "github.com/xbpk3t/dots";
  # serve host 的 GitHub label 观察源；由 archon-init 从 bundled pack 的 binding 生成。
  webhookSourcesFile = "${homeDir}/.archon/webhook-sources.json";

  # wake/serve job 会继续暂停的 run、拉起触发后的流程；launchd/systemd 默认 PATH 很窄，
  # 需要和交互式 shell 一样能找到 task/claude/gh/bun/uv 等（同 dagu.nix 的 schedulerPath）。
  servicePath = lib.concatStringsSep ":" (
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

  serviceEnv = ''
    export PATH=${servicePath}
    export ARCHON_TELEMETRY_DISABLED=1
  ''
  + lib.optionalString (cfg.hostId != null) ''
    export ARCHON_TRIGGER_HOST=${lib.escapeShellArg cfg.hostId}
  ''
  + ''
    # hm-session-vars.sh 会无条件展开未定义变量；systemd/launchd 环境很窄。
    set +u
    source ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
    set -u
  '';

  # worker 用 `workflow wake --watch` 做 continuation host；serve 同时托管
  # Web/API 与 continuation。两者互斥（见 assertions），避免重复继续 paused run。
  wakeScript = pkgs.writeShellApplication {
    name = "archon-wake";
    excludeShellChecks = [
      "SC1090"
      "SC1091"
    ];
    text = ''
      ${serviceEnv}
      exec ${pkgs.archon}/bin/archon workflow wake --watch
    '';
  };

  serveScript = pkgs.writeShellApplication {
    name = "archon-serve";
    excludeShellChecks = [
      "SC1090"
      "SC1091"
    ];
    text = ''
      ${serviceEnv}
      export HOST=${lib.escapeShellArg cfg.serve.host}
      ${lib.optionalString (cfg.serve.publicUrl != null) ''
        export ARCHON_PUBLIC_URL=${lib.escapeShellArg cfg.serve.publicUrl}
      ''}
      # 只让 serve host 观察 GitHub 事件；首次 activation 前文件可能尚未生成。
      if [ -f ${lib.escapeShellArg webhookSourcesFile} ]; then
        export ARCHON_WEBHOOK_SOURCES=${lib.escapeShellArg webhookSourcesFile}
      fi
      exec ${pkgs.archon}/bin/archon serve --port ${toString cfg.serve.port}
    '';
  };

  # serve.ts 只在 ARCHON_HOME/server/<version>/archon-server-<target> 与
  # web-dist/<version>/ 存在时跳过下载；路径必须与上游 BUNDLED_VERSION/资产名一致。
  serveAssetTarget =
    {
      x86_64-linux = "linux-x64";
      aarch64-darwin = "darwin-arm64";
    }
    .${pkgs.stdenv.hostPlatform.system}
      or (throw "archon: unsupported system ${pkgs.stdenv.hostPlatform.system}");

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

  # 把 ~/Desktop/dots/.worktrees/* 同步成 folder project（如 dots-optimize-herdr-app）。
  # worktree 是动态状态，写不进 Nix；脚本幂等：已存在跳过，已消失的 worktree 项目移除
  # （只移除 path 已不存在的，不 --force；运行中的会被 CLI 拒绝）。
  worktreesSyncScript = pkgs.writeShellApplication {
    name = "archon-worktrees-sync";
    runtimeInputs = [
      pkgs.archon
      pkgs.git
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      export ARCHON_TELEMETRY_DISABLED=1
      checkout=${lib.escapeShellArg checkout}
      if [ ! -d "$checkout" ] || ! git -C "$checkout" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        exit 0
      fi

      worktree_prefix="$checkout/.worktrees/"
      declare -a worktrees=()
      while IFS= read -r line; do
        case "$line" in
          "worktree "*) path=''${line#worktree } ;;
          *) continue ;;
        esac
        [ -d "$path" ] || continue
        case "$path" in
          "$worktree_prefix"*) worktrees+=("$path") ;;
        esac
      done < <(git -C "$checkout" worktree list --porcelain)

      if ! projects=$(archon project list --json 2>/dev/null); then
        exit 0
      fi

      declare -A current=()
      for path in "''${worktrees[@]}"; do
        current["$path"]=1
      done

      while IFS=$'\t' read -r id name path; do
        [ -n "$id" ] || continue
        if [ -z "''${current[$path]:-}" ] || [ ! -d "$path" ]; then
          echo "archon-worktrees-sync: remove $name ($path)" >&2
          if ! archon project remove --project "$id" --json >/dev/null 2>&1; then
            echo "archon-worktrees-sync: could not remove $name (in use?)" >&2
          fi
        fi
      done < <(jq -r --arg prefix "$worktree_prefix" '
        .projects[]
        | select(.kind == "folder")
        | select(.key | startswith("_folder/dots-"))
        | select(.path | startswith($prefix))
        | [.id, .name, .path] | @tsv
      ' <<<"$projects")

      if ! projects=$(archon project list --json 2>/dev/null); then
        exit 0
      fi

      for path in "''${worktrees[@]}"; do
        name="dots-$(basename "$path")"
        if jq -e --arg name "$name" --arg path "$path" '
          .projects[]
          | select(.kind == "folder" and .name == $name and .path == $path)
        ' >/dev/null <<<"$projects"; then
          continue
        fi
        if archon project add --path "$path" --folder --name "$name" --json >/dev/null 2>&1; then
          echo "archon-worktrees-sync: add $name ($path)"
        else
          echo "archon-worktrees-sync: failed to add $name ($path)" >&2
        fi
      done
    '';
  };

  # 机器级状态不能静态写进 Nix：project 注册在数据库；binding 含每个 ARCHON_HOME
  # 随机生成的 runAsUserId，以及 hostId/cwd。activation 幂等补齐。
  initScript = pkgs.writeShellApplication {
    name = "archon-init";
    runtimeInputs = [
      pkgs.archon
      pkgs.coreutils
      pkgs.diffutils
      pkgs.git
      pkgs.jq
    ];
    text = ''
      export ARCHON_TELEMETRY_DISABLED=1
      ${lib.optionalString (cfg.hostId != null) ''
        export ARCHON_TRIGGER_HOST=${lib.escapeShellArg cfg.hostId}
      ''}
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
      ${lib.optionalString cfg.serve.enable ''
        # label -> intake -> build-queue：run-ended trigger 落 triggers，事件 binding
        # 只进 ARCHON_WEBHOOK_SOURCES 观察源；不配 webhookSecretEnv，走 60s 轮询。
        mkdir -p "$tmp/observe"
        if ! err=$(archon pack bindings sdlc \
          --repo ${lib.escapeShellArg sdlcRepo} \
          --cwd ${lib.escapeShellArg checkout} \
          --only build-after-intake,intake-labels \
          --out "$tmp/observe" 2>&1 >/dev/null); then
          echo "archon-init: pack bindings (observe) failed: $err" >&2
          exit 0
        fi

        event_binding=""
        for f in "$tmp/observe"/*.json; do
          [ -f "$f" ] || continue
          case "$(basename "$f")" in
            *-intake-labels-*.json) event_binding="$f" ;;
            *)
              dst="$HOME/.archon/triggers/$(basename "$f")"
              if [ ! -f "$dst" ] || ! cmp -s "$f" "$dst"; then
                if ! err=$(archon trigger add "$f" 2>&1 >/dev/null); then
                  echo "archon-init: trigger add failed: $err" >&2
                fi
              fi
              ;;
          esac
        done

        if [ -n "$event_binding" ]; then
          if ! err=$(jq -n --slurpfile b "$event_binding" --arg cwd ${lib.escapeShellArg checkout} '{
            version: 1,
            sources: [{
              sourceInstanceId: "sdlc-xbpk3t-dots-github",
              module: "archon:github",
              config: {
                version: 1,
                host: "github.com",
                bindings: [
                  $b[0].binding,
                  {
                    bindingId: "sdlc-xbpk3t-dots-pr-summary",
                    hostId: $b[0].binding.hostId,
                    runAsUserId: $b[0].binding.runAsUserId,
                    resource: "sdlc:github.com/xbpk3t/dots:pr-summary",
                    capacity: 1,
                    overlap: "queue",
                    launch: {
                      cwd: $cwd,
                      workflowName: "pr-summary",
                      inputs: {},
                      isolation: { kind: "default" }
                    },
                    selector: {
                      kind: "issue.lifecycle",
                      actions: ["opened"],
                      repository: { host: "github.com", path: "xbpk3t/dots" }
                    },
                    inputMapping: {
                      issue_number: { source: "field", field: "subject.number" },
                      repo_path: { source: "field", field: "repository.path" }
                    }
                  }
                ]
              },
              observe: { everySeconds: 60 }
            }]
          }' 2>&1 > "$tmp/observe/webhook-sources.json"); then
            echo "archon-init: webhook sources render failed: $err" >&2
            exit 0
          fi
          dst=$HOME/.archon/webhook-sources.json
          if [ ! -f "$dst" ] || ! cmp -s "$tmp/observe/webhook-sources.json" "$dst"; then
            mkdir -p "$HOME/.archon"
            install -m 0644 "$tmp/observe/webhook-sources.json" "$dst.tmp.$$"
            mv -f "$dst.tmp.$$" "$dst"
          fi
        fi
      ''}
      # 立即同步一次 worktree folder project；之后由 timer/launchd 周期同步。
      ${lib.getExe worktreesSyncScript} || true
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
    ".archon/plugins/archon-provider-pi" = {
      force = true;
      source = "${pkgs.archon}/libexec/archon/archon-provider-pi";
    };
    ".archon/plugins/photon_rs_bg.wasm" = {
      force = true;
      source = "${pkgs.archon}/libexec/archon/photon_rs_bg.wasm";
    };
    ".archon/plugins/installed/coleam00/Archon/plugins/forge-github/receipt.json" = {
      force = true;
      source = "${pkgs.archon.pluginReceipts}/forge-github.json";
    };
    ".archon/plugins/installed/coleam00/Archon/plugins/provider-claude/receipt.json" = {
      force = true;
      source = "${pkgs.archon.pluginReceipts}/provider-claude.json";
    };
    ".archon/plugins/installed/coleam00/Archon/plugins/provider-pi/receipt.json" = {
      force = true;
      source = "${pkgs.archon.pluginReceipts}/provider-pi.json";
    };
  };
in
{
  options.modules.AI.archon = with lib; {
    cli.enable = mkEnableOption "Archon CLI, plugins, home config, init, cleanup and worktree sync";

    wake.enable = mkEnableOption "Archon wake service (worker continuation host; requires cli)";

    serve = {
      enable = mkEnableOption "Archon serve web console + continuation host (requires cli; conflicts with wake)";

      port = mkOption {
        type = types.port;
        default = infraPorts.archonServePort;
        description = "Port archon serve listens on.";
      };

      host = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Bind address for archon serve (exported as HOST). Keep loopback and expose through tailnet ingress.";
      };

      publicUrl = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Optional ARCHON_PUBLIC_URL (e.g. \"https://archon.lucc.dev\").";
      };
    };

    hostId = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Explicit ARCHON_TRIGGER_HOST for this host (fleet node name).";
    };

    memoryHigh = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryHigh for the archon-wake / archon-serve service (e.g. \"1000M\").";
    };

    memoryMax = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryMax for the archon-wake / archon-serve service (e.g. \"1500M\").";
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
    {
      assertions = [
        {
          assertion = !(cfg.wake.enable && cfg.serve.enable);
          message = "modules.AI.archon: wake.enable and serve.enable are mutually exclusive; serve replaces wake on its host.";
        }
        {
          assertion = !(cfg.wake.enable || cfg.serve.enable) || cfg.cli.enable;
          message = "modules.AI.archon: wake.enable / serve.enable require cli.enable = true.";
        }
      ];
    }

    (lib.mkIf cfg.cli.enable {
      home = {
        packages = [
          pkgs.archon
          initScript
        ]
        # Archon 的 SDLC script 节点用 `runtime: bun`；未启用 bun 的 host
        # 需要由 Archon 模块自己保证 PATH 上有 bun。
        ++ lib.optional (!config.programs.bun.enable) pkgs.bun;

        # 固定关闭匿名 telemetry（更新检查无 opt-out，保留）。
        sessionVariables = {
          ARCHON_TELEMETRY_DISABLED = "1";
        }
        // lib.optionalAttrs (cfg.hostId != null) {
          ARCHON_TRIGGER_HOST = cfg.hostId;
        }
        // lib.optionalAttrs (cfg.serve.publicUrl != null) {
          ARCHON_PUBLIC_URL = cfg.serve.publicUrl;
        };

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
        # 等 linkGeneration 把 ~/.archon/config.yaml 链好；新状态默认落本地 SQLite。
        activation.archonInit = lib.hm.dag.entryAfter [ "writeBoundary" "linkGeneration" ] ''
          run ${lib.getExe initScript}
        '';
      };
    })

    (lib.mkIf (cfg.cli.enable && cfg.serve.enable) {
      # serve 资产按 upstream 的固定目录布局放进 ARCHON_HOME；指向 Nix store，
      # 命中 existsSync 后 serve.ts 不再联网下载 server/web-dist。
      # 同时列入 home.packages，让 size gate 也量到它的 closure。
      home.packages = [ pkgs.archon.serveAssets ];
      home.file = {
        ".archon/server/${pkgs.archon.version}/archon-server-${serveAssetTarget}" = {
          force = true;
          source = "${pkgs.archon.serveAssets}/server/archon-server-${serveAssetTarget}";
        };
        ".archon/web-dist/${pkgs.archon.version}" = {
          force = true;
          source = "${pkgs.archon.serveAssets}/web-dist";
        };
      };
    })

    (lib.mkIf (cfg.cli.enable && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user = {
        services = {
          archon-wake = lib.mkIf cfg.wake.enable {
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

          archon-serve = lib.mkIf cfg.serve.enable {
            Unit = {
              Description = "Archon serve (web console, API and continuation host)";
              After = [ "sops-nix.service" ];
            };
            Service = {
              ExecStart = lib.getExe serveScript;
              Restart = "always";
              RestartSec = 10;
              WorkingDirectory = homeDir;
              Environment = [ "HOME=${homeDir}" ];
            }
            // lib.optionalAttrs (cfg.memoryHigh != null) { MemoryHigh = cfg.memoryHigh; }
            // lib.optionalAttrs (cfg.memoryMax != null) { MemoryMax = cfg.memoryMax; };
            Install.WantedBy = [ "default.target" ];
          };

          archon-cleanup = {
            Unit.Description = "Archon: remove merged worktrees";
            Service = {
              Type = "oneshot";
              ExecStart = lib.getExe cleanupScript;
              WorkingDirectory = homeDir;
              Environment = [ "HOME=${homeDir}" ];
            };
          };

          archon-worktrees-sync = {
            Unit.Description = "Archon: sync dots worktree folder projects";
            Service = {
              Type = "oneshot";
              ExecStart = lib.getExe worktreesSyncScript;
              WorkingDirectory = homeDir;
              Environment = [ "HOME=${homeDir}" ];
            };
          };
        };

        timers.archon-cleanup = {
          Unit.Description = "Archon merged-worktree cleanup every 6 hours";
          # 只用 OnBootSec/OnUnitActiveSec；Persistent= 对非 OnCalendar 定时器无效。
          Timer = {
            OnBootSec = "5min";
            OnUnitActiveSec = "6h";
          };
          Install.WantedBy = [ "timers.target" ];
        };

        timers.archon-worktrees-sync = {
          Unit.Description = "Archon worktree folder project sync every 2 minutes";
          Timer = {
            OnBootSec = "1min";
            OnUnitActiveSec = "2min";
          };
          Install.WantedBy = [ "timers.target" ];
        };
      };
    })

    (lib.mkIf (cfg.cli.enable && pkgs.stdenv.hostPlatform.isDarwin) {
      launchd.agents = {
        archon-wake = lib.mkIf cfg.wake.enable {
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

        archon-serve = lib.mkIf cfg.serve.enable {
          enable = true;
          domain = "user";
          config = {
            Label = "local.archon.serve";
            ProgramArguments = [ (lib.getExe serveScript) ];
            RunAtLoad = true;
            KeepAlive = true;
            ThrottleInterval = 10;
            WorkingDirectory = homeDir;
            StandardOutPath = "${homeDir}/Library/Logs/archon-serve.log";
            StandardErrorPath = "${homeDir}/Library/Logs/archon-serve.log";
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

        archon-worktrees-sync = {
          enable = true;
          domain = "user";
          config = {
            Label = "local.archon.worktrees-sync";
            ProgramArguments = [ (lib.getExe worktreesSyncScript) ];
            StartInterval = 120;
            RunAtLoad = true;
            ProcessType = "Background";
            WorkingDirectory = homeDir;
            StandardOutPath = "${homeDir}/Library/Logs/archon-worktrees-sync.log";
            StandardErrorPath = "${homeDir}/Library/Logs/archon-worktrees-sync.log";
            EnvironmentVariables.HOME = homeDir;
          };
        };
      };
    })
  ];
}
