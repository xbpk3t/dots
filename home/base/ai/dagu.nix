{
  config,
  hostMeta,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.dagu;
  infraPorts = import ../../../lib/meta/facts/infra-ports.nix;
in
{
  options.modules.AI.dagu = with lib; {
    role = mkOption {
      type = types.enum [
        "server"
        "worker"
      ];
      default = "worker";
      description = ''
        server: UI, API, scheduler and coordinator in one `dagu start-all` process (Linux only).
        worker: executes runs dispatched by a coordinator (default).
      '';
    };

    host = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Dagu web UI bind address (server role).";
    };

    port = mkOption {
      type = types.port;
      default = infraPorts.daguWebPort;
      description = "Dagu web UI port (server role).";
    };

    allowedHosts = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Host names the server answers to without credentials (e.g. [ \"dagu.lucc.dev\" ] behind a reverse proxy).";
    };

    coordinator = {
      host = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Coordinator gRPC bind address (server role).";
      };

      advertise = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address workers use to reach the coordinator (server role).";
      };

      port = mkOption {
        type = types.port;
        default = infraPorts.daguCoordinatorPort;
        description = "Coordinator gRPC port (server role).";
      };
    };

    worker = {
      coordinators = mkOption {
        type = types.listOf types.str;
        default = [
          "${mylib.fleet.nodes."nixos-vps-dev".tailscale.ip}:${toString infraPorts.daguCoordinatorPort}"
        ];
        description = "Coordinator addresses; defaults to nixos-vps-dev's tailnet endpoint (worker role).";
      };

      id = mkOption {
        type = types.str;
        default = hostMeta.hostName;
        description = "Worker node id; defaults to the fleet node name (worker role).";
      };

      labels = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Extra worker labels matched by DAG worker_selector and nodes selectors (worker role); merged over the default `host = <node>` label.";
      };
    };

    memoryHigh = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryHigh for dagu services (e.g. \"150M\").";
    };

    memoryMax = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Optional systemd MemoryMax for dagu services (e.g. \"300M\").";
    };
  };

  config = lib.mkIf cfg.enable (
    let
      isServer = cfg.role == "server";
      isWorker = cfg.role == "worker";
      isLinux = pkgs.stdenv.hostPlatform.isLinux;
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      workerLabels = {
        host = hostMeta.hostName;
      }
      // cfg.worker.labels;

      dagFiles = lib.filterAttrs (name: type: type == "regular" && lib.hasSuffix ".yml" name) (
        builtins.readDir ./dagu
      );

      daguBin = "${pkgs.dagu}/bin/dagu";

      schedulerPath = lib.concatStringsSep ":" (
        [
          "${config.home.profileDirectory}/bin"
          "${config.home.homeDirectory}/.nix-profile/bin"
          "${config.home.homeDirectory}/go/bin"
          "${config.programs.pnpm.pnpmHome}/bin"
        ]
        ++ lib.optionals isDarwin [ "/opt/homebrew/bin" ]
        ++ [
          "/run/current-system/sw/bin"
          "/usr/local/bin"
          "/usr/bin"
          "/bin"
          "/usr/sbin"
          "/sbin"
        ]
      );

      daguScript =
        name: command:
        pkgs.writeShellApplication {
          inherit name;
          # source 的是 store 里的 hm-session-vars.sh；shellcheck 不跟随 source，
          # 放过 SC1090/SC1091。
          excludeShellChecks = [
            "SC1090"
            "SC1091"
          ];
          text = ''
            export PATH=${schedulerPath}
            # 让 unit 的 store 路径依赖 configFile：config 改动时 ExecStart 变化，
            # HM switch 才会重启服务（否则只换 ~/.dagu/config.yaml 不会重启）。
            # config: ${configFile}
            # hm-session-vars.sh 是给交互式登录 shell 生成的，会无条件展开
            # $TERMINFO_DIRS / $TERM 等变量；launchd agent 只给 HOME，而
            # writeShellApplication 注入的 `set -u` 会让 source 直接以
            # "unbound variable" 退出（服务于是被反复重启）。
            # 只在 source 这段关掉 nounset。
            set +u
            source ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
            set -u
            exec ${daguBin} ${command} "$@"
          '';
        };

      serverScript = daguScript "dagu-server" "start-all --dags=${config.home.homeDirectory}/.dagu/dags";
      workerScript = daguScript "dagu-worker" "worker";

      mkDaguService = description: script: {
        Unit = {
          Description = description;
          After = [ "sops-nix.service" ];
        };
        Service = {
          ExecStart = lib.getExe script;
          Restart = "always";
          RestartSec = 10;
          WorkingDirectory = config.home.homeDirectory;
          Environment = [ "HOME=${config.home.homeDirectory}" ];
        }
        // lib.optionalAttrs (cfg.memoryHigh != null) { MemoryHigh = cfg.memoryHigh; }
        // lib.optionalAttrs (cfg.memoryMax != null) { MemoryMax = cfg.memoryMax; };
        Install.WantedBy = [ "default.target" ];
      };

      configFile = (pkgs.formats.yaml { }).generate "dagu-config" (
        {
          # dagu 2.13 起默认禁用。nix home-manager 的 DAG symlink 目标在 dags_dir 外，
          # 不开则全部不加载。
          dag_discovery.symlinks = true;

          auth.mode = "none";

          tz = "Asia/Shanghai";

          check_updates = false;
          log_format = "text";
          debug = false;

          # systemd/launchd 自带重启，健康检查端口不需要。
          scheduler.port = 0;
          coordinator.enabled = isServer;
        }
        // lib.optionalAttrs isServer {
          inherit (cfg) host port;
          coordinator = {
            enabled = true;
            inherit (cfg.coordinator) host advertise port;
            health_port = 0;
          };
        }
        // lib.optionalAttrs isWorker {
          worker = {
            inherit (cfg.worker) coordinators id;
            labels = workerLabels;
          };
        }
        // lib.optionalAttrs (cfg.allowedHosts != [ ]) {
          allowed_hosts = cfg.allowedHosts;
        }
      );
    in
    {
      assertions = [
        {
          assertion = !(isServer && isDarwin);
          message = "modules.AI.dagu: server role is supported on Linux (systemd) only.";
        }
        {
          assertion = !isWorker || (cfg.worker.id != "" && cfg.worker.coordinators != [ ]);
          message = "modules.AI.dagu: worker role requires worker.id and worker.coordinators.";
        }
      ];

      home.packages = [ pkgs.dagu ];
      modules.os.shell.urls.enable = lib.mkDefault true;

      # DAG 定义只部署到 server，按文件 symlink（不整个目录 —— dagu 会在
      # ~/.dagu/dags 里维护运行态 .dag.index，目录 symlink 到 nix store 会变成
      # 只读导致写入失败）。worker 随 run 拿到 DAG 定义，不需要本地 yml。
      #
      # home.file 使用扁平 key（".dagu/dags/<file>.yml".source），不能嵌套目录形式，
      # 否则 HM 会把 ".dagu/dags" 当文件条目导致 build 失败的 option 错误。
      # force = true 保留：覆盖 dagu 2.10 首次运行自动生成的 example-*.yaml 中同名占位，
      # 避免被 dagu 自动生成物遮蔽。
      home.file = {
        ".dagu/config.yaml" = {
          force = true;
          source = configFile;
        };
      }
      // lib.optionalAttrs isServer (
        lib.mapAttrs' (
          name: _:
          lib.nameValuePair ".dagu/dags/${name}" {
            source = ./dagu/${name};
            force = true;
          }
        ) dagFiles
      );

      launchd.agents.dagu-worker = lib.mkIf (isDarwin && isWorker) {
        enable = true;
        domain = "user";
        config = {
          Label = "local.dagu.worker";
          ProgramArguments = [ "${workerScript}/bin/dagu-worker" ];
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 10;
          WorkingDirectory = config.home.homeDirectory;
          StandardOutPath = "${config.home.homeDirectory}/Library/Logs/dagu-worker.log";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/dagu-worker.log";
          EnvironmentVariables = {
            HOME = config.home.homeDirectory;
          };
        };
      };

      systemd.user.services.dagu-server = lib.mkIf (isLinux && isServer) (
        mkDaguService "Dagu server (UI, scheduler, coordinator)" serverScript
      );

      systemd.user.services.dagu-worker = lib.mkIf (isLinux && isWorker) (
        mkDaguService "Dagu worker" workerScript
      );
    }
  );
}
