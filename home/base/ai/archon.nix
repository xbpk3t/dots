{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.archon;
  homeDir = config.home.homeDirectory;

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
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home = {
        packages = [ pkgs.archon ];

        # 固定关闭匿名 telemetry（更新检查无 opt-out，保留）。
        # ~/.archon/config.yaml 留给 archon 自己写（setup/ai/capacity 会改它）。
        sessionVariables.ARCHON_TELEMETRY_DISABLED = "1";
        file = pluginFiles;
      };
    })

    (lib.mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user.services.archon-wake = {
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
        }
        // lib.optionalAttrs (cfg.memoryHigh != null) { MemoryHigh = cfg.memoryHigh; }
        // lib.optionalAttrs (cfg.memoryMax != null) { MemoryMax = cfg.memoryMax; };
        Install.WantedBy = [ "default.target" ];
      };
    })

    (lib.mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isDarwin) {
      launchd.agents.archon-wake = {
        enable = true;
        domain = "user";
        config = {
          Label = "local.archon.wake";
          ProgramArguments = [ (lib.getExe wakeScript) ];
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 10;
          WorkingDirectory = homeDir;
          StandardOutPath = "${homeDir}/Library/Logs/archon-wake.log";
          StandardErrorPath = "${homeDir}/Library/Logs/archon-wake.log";
          EnvironmentVariables.HOME = homeDir;
        };
      };
    })
  ];
}
