{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.dagu;
in
{
  options.modules.AI.dagu = with lib; {
    enable = mkEnableOption "Enable Dagu";

    web = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable the Dagu web UI. The scheduler can run without it.";
      };
    };

    port = mkOption {
      type = types.port;
      default = 8080;
      description = "Dagu web UI port.";
    };

    host = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Dagu web UI bind address (e.g. the tailnet IP on a VPS).";
    };

    schedulerPort = mkOption {
      type = types.port;
      default = 8090;
      description = "Dagu scheduler health-check port; 0 disables it.";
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
            # hm-session-vars.sh 是给交互式登录 shell 生成的，会无条件展开
            # $TERMINFO_DIRS / $TERM 等变量；launchd agent 只给 HOME，而
            # writeShellApplication 注入的 `set -u` 会让 source 直接以
            # "unbound variable" 退出（scheduler 于是被 launchd 反复重启）。
            # 只在 source 这段关掉 nounset。
            set +u
            source ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
            set -u
            exec ${daguBin} ${command} "$@"
          '';
        };

      schedulerScript = daguScript "dagu-scheduler" "scheduler --dags=${config.home.homeDirectory}/.dagu/dags";
      serverScript = daguScript "dagu-server" "server";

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
    in
    {
      home.packages = [ pkgs.dagu ];
      modules.os.shell-tools.urls.enable = lib.mkDefault true;

      # DAG 定义按文件管理（不整个目录 symlink —— dagu 会在 ~/.dagu/dags 里
      # 维护运行态 .dag.index，目录 symlink 到 nix store 会变成只读导致写入失败）。
      # 每个 yaml 是到 nix store 的不可变 symlink；dagu 只读不写回，安全。
      #
      # home.file 使用扁平 key（".dagu/dags/<file>.yml".source），不能嵌套目录形式，
      # 否则 HM 会把 ".dagu/dags" 当文件条目导致 build 失败的 option 错误。
      # force = true 保留：覆盖 dagu 2.10 首次运行自动生成的 example-*.yaml 中同名占位，
      # 避免被 dagu 自动生成物遮蔽。
      home.file = {
        ".dagu/config.yaml" = {
          force = true;
          source = (pkgs.formats.yaml { }).generate "dagu-config" {
            # dagu 2.13 起默认禁用。nix home-manager 的 DAG symlink 目标在 dags_dir 外，
            # 不开则全部不加载。
            dag_discovery.symlinks = true;

            inherit (cfg) host port;
            scheduler.port = cfg.schedulerPort;

            auth.mode = "none";

            tz = "Asia/Shanghai";

            check_updates = false;
            log_format = "text";
            debug = false;
          };
        };
      }
      // lib.mapAttrs' (
        name: _:
        lib.nameValuePair ".dagu/dags/${name}" {
          source = ./dagu/${name};
          force = true;
        }
      ) dagFiles;

      launchd.agents.dagu-scheduler = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        enable = true;
        domain = "user";
        config = {
          Label = "local.dagu.scheduler";
          ProgramArguments = [ "${schedulerScript}/bin/dagu-scheduler" ];
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 10;
          WorkingDirectory = config.home.homeDirectory;
          StandardOutPath = "${config.home.homeDirectory}/Library/Logs/dagu-scheduler.log";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/dagu-scheduler.log";
          EnvironmentVariables = {
            HOME = config.home.homeDirectory;
          };
        };
      };

      systemd.user.services.dagu-scheduler = lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
        mkDaguService "Dagu scheduler" schedulerScript
      );

      systemd.user.services.dagu-web = lib.mkIf (pkgs.stdenv.hostPlatform.isLinux && cfg.web.enable) (
        mkDaguService "Dagu web UI" serverScript
      );
    }
  );
}
