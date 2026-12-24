{
  config,
  hostMeta,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.infra.nezha;
in
{
  options.modules.infra.nezha = {
    hub = {
      enable = lib.mkEnableOption "Nezha dashboard (hub)";

      port = lib.mkOption {
        type = lib.types.port;
        default = lib.attrByPath [ "nezha" "port" ] mylib.fleet.nezha.defaultPort hostMeta;
        description = "Nezha dashboard and agent gRPC port (hostMeta.nezha.port or the fleet default).";
      };

      listenHost = lib.mkOption {
        type = lib.types.str;
        default = "0.0.0.0";
        description = ''
          Address the Nezha dashboard listens on.

          Keep 0.0.0.0 so the agent connection does not race tailscaled's
          interface setup; access is restricted by the tailscale0 firewall
          rule below.
        '';
      };
    };

    agent = {
      enable = lib.mkEnableOption "Nezha agent";

      server = lib.mkOption {
        type = lib.types.str;
        example = "100.101.189.7:8008";
        description = "Nezha dashboard address (tailnet IP:port) the agent connects to.";
      };

      uuid = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Stable agent UUID. Generate once with `uuidgen` and set it in the
          host module; do not derive it from FQDN.
        '';
      };
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = !cfg.agent.enable || cfg.agent.uuid != null;
          message = "modules.infra.nezha.agent.uuid must be set by the host when the agent is enabled.";
        }
        {
          assertion =
            !cfg.hub.enable
            || cfg.hub.port == lib.attrByPath [ "nezha" "port" ] mylib.fleet.nezha.defaultPort hostMeta;
          message = "modules.infra.nezha.hub.port must match hostMeta.nezha.port (or the fleet default) so agents can dial the hub.";
        }
      ];
    }

    (lib.mkIf cfg.hub.enable {
      services.nezha = {
        enable = true;
        settings = {
          listenhost = cfg.hub.listenHost;
          listenport = cfg.hub.port;

          # 30 天；默认 1 小时，空闲的浏览器第二天就会掉登录。
          jwt_timeout = 720;

          # Historical metrics (1d/7d/30d) need the built-in TSDB.
          tsdb = {
            data_path = "/var/lib/nezha/tsdb";
            retention_days = 30;
            min_free_disk_space_gb = 1;
            max_memory_mb = 256;
            write_buffer_size = 512;
            write_buffer_flush_interval = 5;
          };
        };

        jwtSecretFile = config.sops.secrets.NEZHA_JWT_SK.path;
        agentSecretFile = config.sops.secrets.NEZHA_AGENT_SK.path;
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.hub.port ];
    })

    (lib.mkIf cfg.agent.enable {
      services.nezha-agent = {
        enable = true;
        settings = {
          inherit (cfg.agent) server uuid;

          disable_command_execute = true;
        };

        genUuid = false;
        clientSecretFile = config.sops.secrets.NEZHA_AGENT_SK.path;
      };
    })
  ];
}
