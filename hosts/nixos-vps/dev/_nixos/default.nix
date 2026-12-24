{
  config,
  lib,
  pkgs,
  ...
}:
let
  ports = import ../../../../lib/meta/facts/infra-ports.nix;
  serviceDomains = import ../../../../lib/meta/facts/service-domains.nix;

  uiUpstreams = {
    nezha = config.modules.infra.nezha.hub.port;
    gatus = config.modules.infra.gatus.port;
    archon = ports.archonServePort;
  };

  uiMatchers = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: host: "	@ui_${name} host ${host}") serviceDomains.devUi
  );

  uiHandles = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: _: ''
      		handle @ui_${name} {
      			encode zstd gzip
      			reverse_proxy http://127.0.0.1:${toString uiUpstreams.${name}} {
      				header_up X-Forwarded-Proto {http.request.header.X-Forwarded-Proto}
          ${lib.optionalString (name == "archon") "flush_interval -1"}
      			}
      		}
    '') serviceDomains.devUi
  );

  caddyfile = lib.replaceStrings [ "# __UI_MATCHERS__" "# __UI_HANDLES__" ] [ uiMatchers uiHandles ] (
    builtins.readFile ../Caddyfile
  );
in
{
  imports = [
    ../../../_base/nixos-vps/default.nix
    ../../../../secrets/default.nix
  ];

  modules = {
    networking.tailscale = {
      exitNode = true;
    };

    infra = {
      singbox-server.enable = true;

      niks3.enable = true;
      hydra.enable = true;

      comin = {
        # sshd/tailscaled 基线由模块固定加上，这里只声明本机增量。
        extraHealthUnits = [
          "docker.service"
          "sing-box.service"
          "nezha.service"
          "nezha-agent.service"
          "tailscale-serve.service"
          "archon-postgres.service"
        ];
      };

      # Archon 共享 install 的专用 PostgreSQL（不与 Hydra 的 PG16 共用）。
      archonPostgres.enable = true;

      gatus = {
        enable = true;
        # lucc.dev 已在 Resend 验证；用服务专用地址发信，收件人走全局身份邮箱。
        from = "Gatus <gatus@lucc.dev>";
      };
      # 稳定 UUID：`uuidgen` 生成一次后固定，避免 hostname/FQDN 变化导致重复注册。
      nezha.agent.uuid = "2fe2025b-cc20-4e43-b0dc-d9d24c31fbe4";
    };
  };

  # Nezha state backup: keep the SQLite DB and the dashboard config in a
  # dedicated restic repo under the existing R2 backup bucket. The restic
  # NixOS module provides the systemd timer, encryption, retention and the
  # `restic-nezha` wrapper; no custom timer.
  sops.templates = {
    "restic-nezha-repository".content = "s3:${config.sops.placeholder.CF_R2_ENDPOINT}/agt-backup/nezha";
    "restic-archon-repository".content =
      "s3:${config.sops.placeholder.CF_R2_ENDPOINT}/agt-backup/archon";
    "restic-nezha-env".content = ''
      AWS_ACCESS_KEY_ID=${config.sops.placeholder.CF_R2_AK}
      AWS_SECRET_ACCESS_KEY=${config.sops.placeholder.CF_R2_SK}
      AWS_DEFAULT_REGION=auto
    '';
  };

  # LUC-585：China client → agt Caddy → dev 的 kernel-TCP relay。
  # 用 host Caddy（不是 Docker 容器）避免容器启动时 tailnet IP 尚未就绪导致
  # `100.101.189.7:8082` bind 失败；`:8082` 全接口 + 防火墙只放行 tailscale0，
  # 再加 remote_ip 兜底。8080 保留给 qbittorrent（见 home.nix）；8081/8091 被 dagu 占用。
  # 3430 是 Magpie WebUI：Docker 发布到 tailnet IP 时走 userland-proxy，流量进 INPUT，
  # 因此必须在 tailscale0 放行，否则从 tailnet 访问表现为 TCP closed。
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    8082
    ports.magpiePort
  ];

  services = {
    restic.backups = {
      nezha = {
        repositoryFile = config.sops.templates."restic-nezha-repository".path;
        passwordFile = config.sops.secrets.RESTIC_PASSWORD.path;
        environmentFile = config.sops.templates."restic-nezha-env".path;

        # Do not copy a live SQLite file. `.backup` produces a consistent
        # snapshot inside the service's RuntimeDirectory; restic then backs up
        # that copy together with the generated dashboard config.
        backupPrepareCommand = ''
          ${pkgs.sqlite}/bin/sqlite3 /var/lib/nezha/sqlite.db ".backup '/run/restic-backups-nezha/sqlite.db'"
          if [ -f /etc/nezha/config.yaml ]; then
            ${pkgs.coreutils}/bin/cp /etc/nezha/config.yaml /run/restic-backups-nezha/config.yaml
          fi
        '';
        paths = [ "/run/restic-backups-nezha" ];
        backupCleanupCommand = ''
          ${pkgs.coreutils}/bin/rm -f /run/restic-backups-nezha/sqlite.db /run/restic-backups-nezha/config.yaml
        '';

        initialize = true;
        timerConfig = {
          OnCalendar = "hourly";
          Persistent = true;
          RandomizedDelaySec = "5m";
        };
        pruneOpts = [
          "--keep-hourly 24"
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 3"
        ];
        checkOpts = [ "--read-data-subset=1%" ];
        extraBackupArgs = [ "--tag nezha" ];
      };

      # Archon 共享 PostgreSQL 的逻辑备份：pg_dump 走本地 socket（peer 认证，
      # 不需要库密码），再交给已有 R2/restic 仓库；PG 模式下 Archon 自己的
      # home backup 不支持，这里补上。
      archon = {
        repositoryFile = config.sops.templates."restic-archon-repository".path;
        passwordFile = config.sops.secrets.RESTIC_PASSWORD.path;
        environmentFile = config.sops.templates."restic-nezha-env".path;

        backupPrepareCommand = ''
          ${pkgs.util-linux}/bin/runuser -u archon-postgres -- \
            ${pkgs.postgresql_17}/bin/pg_dump \
              -h /run/postgresql-archon \
              -p ${toString config.modules.infra.archonPostgres.port} \
              ${config.modules.infra.archonPostgres.database} > /run/restic-backups-archon/archon.sql
        '';
        paths = [ "/run/restic-backups-archon" ];
        backupCleanupCommand = ''
          ${pkgs.coreutils}/bin/rm -f /run/restic-backups-archon/archon.sql
        '';

        initialize = true;
        timerConfig = {
          OnCalendar = "hourly";
          Persistent = true;
          RandomizedDelaySec = "5m";
        };
        pruneOpts = [
          "--keep-hourly 24"
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 3"
        ];
        checkOpts = [ "--read-data-subset=1%" ];
        extraBackupArgs = [ "--tag archon" ];
      };
    };

    caddy = {
      enable = true;
      openFirewall = false;
      configFile = pkgs.writeText "Caddyfile" caddyfile;
    };

    tailscale.serve = {
      enable = true;
      services = {
        "nezha".endpoints."tcp:80" = "http://127.0.0.1:${toString config.modules.infra.nezha.hub.port}";
      };
    };
  };

  # archon-init 在 HM activation 里注册 project/trigger，必须先等共享 PG 就绪。
  # 用 HM unit 的 wants/after 把 setup 拉进同一事务，首次 switch 也会先建库。
  systemd.services.home-manager-luck.after = [ "archon-postgres-setup.service" ];
  systemd.services.home-manager-luck.wants = [ "archon-postgres-setup.service" ];
}
