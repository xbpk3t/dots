{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.deja;

  dejaVu = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.deja-vu;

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
