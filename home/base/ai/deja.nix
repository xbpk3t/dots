{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.deja;

  # deja-vu: llm-agents 打包，两平台共用；替代 macOS 侧 Homebrew formula。
  dejaVu = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.deja-vu;

  # 聚合机从各开发机拉取已索引会话（远端 export 自带 Ensure，会顺带刷新索引）。
  # 单台失败只记 stderr，不阻塞其余机器；systemd/launchd 按退出码记失败。
  dejaSync = pkgs.writeShellApplication {
    name = "deja-sync";
    runtimeInputs = [ dejaVu ];
    text = ''
      failed=0
      for host in ${lib.escapeShellArgs cfg.sync.peers}; do
        deja sync ssh "$host" --pull || failed=1
      done
      exit "$failed"
    '';
  };
  syncEnabled = cfg.enable && cfg.sync.peers != [ ];
in
{
  options.modules.AI.deja = {
    enable = lib.mkEnableOption "deja-vu local session memory (package, djv alias, sync timer)";

    sync.peers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        SSH hosts to pull indexed session memory from every 30 minutes
        (`deja sync ssh <host> --pull`). Non-empty enables a user timer on the
        aggregator machine; pair with `deja remember` / `deja rules` on one host.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home = {
        packages = [ dejaVu ];
        # 交互式终端短命令；prompt/MCP 仍用 deja（非交互 shell 不展开 alias）。
        shellAliases.djv = "deja";
      };
    })

    # 条件里把 sync.peers 放 pkgs 之前：standalone HM 且未配 peers 时短路，不触发
    # `_module.args.pkgs` 递归（config 定义阶段不能 force pkgs）。
    (lib.mkIf (syncEnabled && pkgs.stdenv.hostPlatform.isDarwin) {
      # 路径/标签与 `deja install sync-timer` 一致，`deja doctor` 能识别。
      launchd.agents."com.deja-vu.sync" = {
        enable = true;
        domain = "user";
        config = {
          Label = "com.deja-vu.sync";
          ProgramArguments = [ (lib.getExe dejaSync) ];
          StartInterval = 1800;
          RunAtLoad = false;
          ProcessType = "Background";
        };
      };
    })

    (lib.mkIf (syncEnabled && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user.services.deja-sync = {
        Unit.Description = "deja: pull session memory from peers";
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe dejaSync;
        };
      };

      systemd.user.timers.deja-sync = {
        Unit.Description = "deja sync every 30 minutes";
        Timer = {
          OnBootSec = "5min";
          OnUnitActiveSec = "30min";
          Persistent = true;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    })
  ];
}
