# Dedicated PostgreSQL 实例，供 Archon 共享 install 使用（dev 作为主宿主）。
# 不复用 Hydra 的默认 PostgreSQL，避免两套业务共享 superuser/数据目录和升级节奏。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.infra.archonPostgres;
  ports = import ../../../lib/meta/facts/infra-ports.nix;
  pg = pkgs.postgresql_17;
  dataDir = "/var/lib/postgresql-archon";
  socketDir = "/run/postgresql-archon";

  # 只信任本机 socket peer 做管理操作；TCP 只接受 tailnet 源地址并以 scram 认证。
  hbaFile = pkgs.writeText "archon-pg_hba.conf" ''
    local all all peer
    host all ${cfg.user} 100.64.0.0/10 scram-sha-256
    host all ${cfg.user} fd7a:115c:a1e0::/48 scram-sha-256
    host all all 127.0.0.1/32 scram-sha-256
    host all all ::1/128 scram-sha-256
  '';

  initdb = pkgs.writeShellScript "archon-postgres-initdb" ''
    set -euo pipefail
    if [ ! -s "$PGDATA/PG_VERSION" ]; then
      ${pg}/bin/initdb -D "$PGDATA" \
        --username=archon-postgres \
        --encoding=UTF8 \
        --locale=C
    fi
  '';

  setupScript = pkgs.writeShellScript "archon-postgres-setup" ''
    set -euo pipefail
    pw="$(${pkgs.coreutils}/bin/cat "$CREDENTIALS_DIRECTORY/db_password")"
    ${pg}/bin/psql -v ON_ERROR_STOP=1 -h ${socketDir} -p ${toString cfg.port} -U archon-postgres -d postgres \
      --set=pw="$pw" <<'SQL'
    SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', '${cfg.user}', :'pw')
    WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '${cfg.user}') \gexec
    ALTER ROLE ${cfg.user} WITH LOGIN PASSWORD :'pw';
    SELECT format('CREATE DATABASE %I OWNER %I', '${cfg.database}', '${cfg.user}')
    WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = '${cfg.database}') \gexec
    ALTER DATABASE ${cfg.database} OWNER TO ${cfg.user};
    SQL
  '';
in
{
  options.modules.infra.archonPostgres = with lib; {
    enable = mkEnableOption "dedicated PostgreSQL instance for the shared Archon install";

    port = mkOption {
      type = types.port;
      default = ports.archonPgPort;
      description = "PostgreSQL TCP port; only tailscale0 is opened by this module.";
    };

    database = mkOption {
      type = types.str;
      default = "archon";
      description = "Database owned by the Archon role.";
    };

    user = mkOption {
      type = types.str;
      default = "archon";
      description = "Login role used by Archon peers.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          (config ? sops) && (config.sops ? secrets) && (config.sops.secrets ? ARCHON_DB_PASSWORD);
        message = "modules.infra.archonPostgres requires sops secret ARCHON_DB_PASSWORD";
      }
    ];

    users.users.archon-postgres = {
      isSystemUser = true;
      group = "archon-postgres";
      home = dataDir;
    };
    users.groups.archon-postgres = { };

    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];

    systemd.services.archon-postgres = {
      description = "Archon dedicated PostgreSQL server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      environment.PGDATA = dataDir;
      preStart = "${initdb}";
      serviceConfig = {
        Type = "notify";
        User = "archon-postgres";
        Group = "archon-postgres";
        ExecStart = lib.concatStringsSep " " [
          "${pg}/bin/postgres"
          "-D ${dataDir}"
          "-p ${toString cfg.port}"
          "-c listen_addresses=*"
          "-c unix_socket_directories=${socketDir}"
          "-c hba_file=${hbaFile}"
          "-c password_encryption=scram-sha-256"
          "-c ssl=off"
        ];
        ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
        KillMode = "mixed";
        KillSignal = "SIGINT";
        Restart = "always";
        TimeoutSec = 120;
        UMask = "0027";
        StateDirectory = "postgresql-archon";
        StateDirectoryMode = "0700";
        RuntimeDirectory = "postgresql-archon";
        RuntimeDirectoryMode = "0750";

        CapabilityBoundingSet = "";
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_NETLINK"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
      };
    };

    systemd.services.archon-postgres-setup = {
      description = "Provision Archon PostgreSQL role and database";
      wantedBy = [ "multi-user.target" ];
      after = [ "archon-postgres.service" ];
      requires = [ "archon-postgres.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "archon-postgres";
        Group = "archon-postgres";
        LoadCredential = "db_password:${config.sops.secrets.ARCHON_DB_PASSWORD.path}";
        ExecStart = "${setupScript}";
      };
    };
  };
}
