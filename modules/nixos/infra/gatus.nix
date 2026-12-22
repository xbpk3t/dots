# Gatus：状态页 + external-endpoints 心跳 + Resend 告警。
#
# 已取代 Healthchecks.io（原 modules/nixos/infra/healthchecks.nix）：
#   - server 在 dev；各 VPS 的 gatus-push.timer 每分钟把 磁盘/待重启/systemd 状态
#     与关键 unit（与 comin 同源 healthUnits）与 comin 两组检查分别 POST 到
#     /api/v1/endpoints/vps_<host>/external 和 /api/v1/endpoints/comin_<host>/external。
#   - 端点、心跳、阈值、收件人由 fleet facts + sops 派生，不再需要外部 Dashboard 配置。
#   - Resend API key / push token 经 sops.templates 渲染成 environmentFile，运行时
#     由 Gatus 的 os.ExpandEnv 注入，不落 /nix/store。
#   - 已知边界：server 在 dev 故障域内，dev 整机/网络失联时无外部观察者。
{
  config,
  globals,
  lib,
  mylib,
  pkgs,
  userMeta,
  ...
}:
let
  cfg = config.modules.infra.gatus;
  ports = import ../../../lib/meta/facts/infra-ports.nix;

  # 与 Hydra tested channel 同一集合：只有 auto-deploy 节点需要 comin 心跳。
  autoHosts = lib.filter (name: (mylib.fleet.nodes.${name}.deploy or { }).auto or false) (
    lib.attrNames mylib.fleet.nodes
  );

  # 本机就是 server 时走 loopback（dev 的推送不需要 ACL）；其它节点走 tailnet。
  pushHost =
    if config.networking.hostName == cfg.serverHost then
      "127.0.0.1"
    else
      mylib.fleet.nodes.${cfg.serverHost}.tailscale.ip;
  pushBaseUrl = "http://${pushHost}:${toString cfg.port}/api/v1/endpoints";

  resendAlert =
    {
      description,
      failureThreshold ? 3,
    }:
    {
      type = "resend";
      send-on-resolved = true;
      failure-threshold = failureThreshold;
      success-threshold = 2;
      inherit description;
    };

  mkPullEndpoint =
    {
      name,
      group,
      url,
      description,
      checkCertificate ? false,
    }:
    {
      inherit name group url;
      interval = "1m";
      conditions = [
        "[STATUS] == 200"
      ]
      ++ lib.optional checkCertificate "[CERTIFICATE_EXPIRATION] > 240h";
      alerts = [ (resendAlert { inherit description; }) ];
    };

  mkExternalEndpoint = group: host: description: {
    name = host;
    inherit group;
    token = "\${GATUS_PUSH_TOKEN}";
    heartbeat.interval = cfg.heartbeatInterval;
    alerts = [
      (resendAlert {
        inherit description;
        failureThreshold = 5;
      })
    ];
  };

  pushScript = pkgs.writeShellApplication {
    name = "gatus-push";
    # CREDENTIALS_DIRECTORY 是 systemd 注入的环境变量（见下方 LoadCredential），
    # shellcheck 看不到它，所以放过 SC2154。
    excludeShellChecks = [ "SC2154" ];
    text = ''
      base_url="${pushBaseUrl}"
      token="$(cat "$CREDENTIALS_DIRECTORY/push-token")"
      host_errors=()
      ${lib.optionalString cfg.check.comin.enable ''
        comin_errors=()
      ''}

      ${lib.optionalString cfg.check.disk.enable ''
        disk_usage="$(${pkgs.coreutils}/bin/df --output=pcent ${lib.escapeShellArg cfg.check.disk.path} | ${pkgs.coreutils}/bin/tail -n 1 | ${pkgs.coreutils}/bin/tr -dc '0-9')"
        if [ "$disk_usage" -ge ${toString cfg.check.disk.maxUsagePercent} ]; then
          host_errors+=("disk usage ''${disk_usage}% >= ${toString cfg.check.disk.maxUsagePercent}%")
        fi
      ''}
      ${lib.optionalString cfg.check.rebootPending.enable ''
        # writeShellApplication 开了 pipefail：find | head 在模块目录多于一个时
        # 会让 find 吃 SIGPIPE（141），整条管道非 0。用 -quit 取第一个目录。
        current_kernel="$(${pkgs.findutils}/bin/find /run/current-system/kernel-modules/lib/modules -mindepth 1 -maxdepth 1 -printf '%f\n' -quit)"
        running_kernel="$(${pkgs.coreutils}/bin/uname -r)"
        if [ "$running_kernel" != "$current_kernel" ]; then
          host_errors+=("reboot pending: running $running_kernel != generation $current_kernel")
        fi
      ''}
      # systemd / 关键 unit：所有 VPS 共用，不按 host 开关。
      systemd_state="$(${pkgs.systemd}/bin/systemctl is-system-running 2>/dev/null || true)"
      if [ "$systemd_state" != "running" ]; then
        systemd_error="systemd state: ''${systemd_state:-unknown}"
        failed_units=()
        while read -r unit _; do
          failed_units+=("$unit")
        done < <(${pkgs.systemd}/bin/systemctl --failed --no-legend --plain 2>/dev/null || true)
        if [ "''${#failed_units[@]}" -gt 0 ]; then
          systemd_error="$systemd_error; failed: ''${failed_units[*]}"
        fi
        host_errors+=("$systemd_error")
      fi

      check_unit() {
        local unit="$1"
        local unit_files state
        unit_files="$(${pkgs.systemd}/bin/systemctl list-unit-files "$unit" --no-legend 2>/dev/null || true)"
        if [ -z "$unit_files" ]; then
          host_errors+=("unit $unit=missing")
          return
        fi
        state="$(${pkgs.systemd}/bin/systemctl is-active "$unit" 2>/dev/null || true)"
        if [ "$state" != "active" ]; then
          host_errors+=("unit $unit=''${state:-unknown}")
        fi
      }
      for unit in ${lib.concatStringsSep " " (map lib.escapeShellArg config.modules.infra.comin.healthUnits)}; do
        check_unit "$unit"
      done

      ${lib.optionalString cfg.check.comin.enable ''
        # comin 没有单一 ready 标志：读 status JSON，汇总成一条 error 字符串。
        # 正常部署/收敛窗口由 Gatus 的 failure-threshold 去抖，主机失联由 heartbeat 兜底。
        if ! comin_json="$(${config.services.comin.package}/bin/comin status --json 2>/dev/null)"; then
          comin_errors+=("comin status failed")
        else
          current_system="$(${pkgs.coreutils}/bin/readlink -f /run/current-system)"
          comin_error="$(${pkgs.jq}/bin/jq -r --arg system "$current_system" '
            .fetcher.git_repository_status as $r
            | ([ $r.remotes[]?
                 | ((.fetch_error_msg // ""), (.main.error_msg // ""))
                 | select(length > 0)
               ] | join("; ")) as $err
            | ($r.remotes[0].main.commit_id // "") as $want
            | (.deployer.deployment.status // "") as $dstatus
            | (.deployer.deployment.generation // {}) as $dep
            | (.builder.generation // {}) as $built
            | if $err != "" then "comin: " + $err
              elif (.is_suspended // false) or (.deployer.is_suspended // false) then "comin suspended"
              elif $dstatus == "failed" then "last comin deployment failed"
              elif $want == "" then "comin desired commit unknown"
              elif (
                ($dstatus == "done"
                 and (($dep.source.git.selected_commit_id // "") == $want)
                 and (($dep.out_path // "") == $system))
                or
                (($built.build_status // "") == "built"
                 and (($built.source.git.selected_commit_id // "") == $want)
                 and (($built.out_path // "") == $system))
              ) then ""
              else "comin not converged: desired " + $want[0:8]
              end
          ' <<<"$comin_json")"
          if [ -n "$comin_error" ]; then
            comin_errors+=("$comin_error")
          fi
        fi
      ''}
      push() {
        local endpoint="$1"
        local success="$2"
        local error="''${3:-}"
        local url="$base_url/$endpoint/external?success=$success"
        if [ -n "$error" ]; then
          local encoded_error
          encoded_error="$(${pkgs.jq}/bin/jq -rn --arg v "$error" '$v | @uri')"
          url="$url&error=$encoded_error"
        fi
        ${pkgs.curl}/bin/curl -fsS --retry 3 --max-time 10 --request POST \
          --header "Authorization: Bearer $token" \
          "$url" >/dev/null
      }
      push_group() {
        local endpoint="$1"
        shift
        if [ "$#" -eq 0 ]; then
          push "$endpoint" true ""
        else
          local reason
          reason="$(printf '%s; ' "$@")"
          reason="''${reason%; }"
          push "$endpoint" false "$reason"
        fi
      }

      push_group "vps_${config.networking.hostName}" "''${host_errors[@]}"
      ${lib.optionalString cfg.check.comin.enable ''
        push_group "comin_${config.networking.hostName}" "''${comin_errors[@]}"
      ''}
    '';
  };
in
{
  options.modules.infra.gatus = {
    enable = lib.mkEnableOption "Gatus status page and push heartbeat server";

    serverHost = lib.mkOption {
      type = lib.types.str;
      default = "nixos-vps-dev";
      description = "Fleet node running the Gatus server (used to derive push URL).";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = ports.gatusPort;
      defaultText = lib.literalExpression "ports.gatusPort";
      description = "Gatus web UI/API port (tailnet only).";
    };

    from = lib.mkOption {
      type = lib.types.str;
      default = "Gatus <onboarding@resend.dev>";
      description = "Resend sender address; must belong to a domain verified in Resend.";
    };

    to = lib.mkOption {
      type = lib.types.str;
      default = userMeta.mail;
      description = "Alert recipient email. 默认取全局身份邮箱。";
    };

    heartbeatInterval = lib.mkOption {
      type = lib.types.str;
      default = "2m";
      description = ''
        External endpoint heartbeat interval：超过该时长没有收到推送就记一次
        心跳失败。主机侧推送周期应小于它（建议 1min）。
      '';
    };

    check = {
      enable = lib.mkEnableOption "push local health checks to Gatus";

      disk = {
        enable = lib.mkEnableOption "disk usage check";

        path = lib.mkOption {
          type = lib.types.str;
          default = "/";
          description = "Filesystem path whose usage is checked.";
        };

        maxUsagePercent = lib.mkOption {
          type = lib.types.addCheck lib.types.ints.positive (n: n <= 100);
          default = 85;
          description = "Report an error when disk usage reaches this percentage.";
        };
      };

      rebootPending.enable = lib.mkEnableOption "reboot-pending check";

      comin.enable = lib.mkEnableOption "comin convergence check";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      services.gatus = {
        enable = true;
        settings = {
          web.port = cfg.port;

          # 默认 memory 无历史；sqlite 落 StateDirectory（/var/lib/gatus）。
          storage = {
            type = "sqlite";
            path = "/var/lib/gatus/gatus.db";
          };

          alerting.resend = {
            # environmentFile 里用 ${RESEND_TOKEN} 替换，secret 不进 store。
            "api-key" = "\${RESEND_TOKEN}";
            inherit (cfg) from to;
          };

          # Gatus 要求至少一个 pull endpoint/suite 才接受配置。
          # 公开服务（services）与 dev 本机内部服务（infra）都走 pull；
          # HTTPS 端点附带证书过期检查（240h 留足 ACME 重试窗口）。
          endpoints = [
            (mkPullEndpoint {
              name = "llm-gateway";
              group = "services";
              url = "${globals.llmGateway}/health";
              description = "LLM gateway health check failed";
              checkCertificate = true;
            })
          ]
          ++ lib.mapAttrsToList (
            name: origin:
            mkPullEndpoint {
              inherit name;
              group = "services";
              url = "${origin}/";
              description = "${name} health check failed";
              checkCertificate = true;
            }
          ) globals.publicServices
          ++ lib.optional config.modules.infra.hydra.enable (mkPullEndpoint {
            name = "hydra";
            group = "infra";
            url = "http://127.0.0.1:${toString config.modules.infra.hydra.port}/";
            description = "Hydra health check failed";
          })
          ++ lib.optional config.modules.infra.niks3.enable (mkPullEndpoint {
            name = "niks3";
            group = "infra";
            url = "http://127.0.0.1:${toString config.modules.infra.niks3.port}/nix-cache-info";
            description = "niks3 health check failed";
          })
          ++ lib.optional config.modules.infra.nezha.hub.enable (mkPullEndpoint {
            name = "nezha";
            group = "infra";
            url = "http://127.0.0.1:${toString config.modules.infra.nezha.hub.port}/";
            description = "Nezha dashboard health check failed";
          });

          # 每个自动部署主机两条 external endpoint：主机聚合健康（vps）与
          # comin 收敛检查（comin）分开告警。comin 端点按 deploy.auto 生成
          # （当前与各机 check.comin.enable 默认同源）。
          external-endpoints =
            map (host: mkExternalEndpoint "vps" host "${host} health check failed") autoHosts
            ++ map (host: mkExternalEndpoint "comin" host "${host} comin health check failed") autoHosts;
        };

        # sops.templates 渲染 RESEND_TOKEN / GATUS_PUSH_TOKEN 的实际值；
        # systemd 以 root 读 environmentFile 后再降权给 DynamicUser。
        environmentFile = config.sops.templates."gatus-env".path;
      };

      sops.templates."gatus-env" = {
        content = ''
          RESEND_TOKEN=${config.sops.placeholder.RESEND_TOKEN}
          GATUS_PUSH_TOKEN=${config.sops.placeholder.GATUS_PUSH_TOKEN}
        '';
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];
    })

    (lib.mkIf cfg.check.enable {
      systemd.services.gatus-push = {
        description = "Push local health checks to Gatus";
        serviceConfig =
          mylib.systemdHardening
          // {
            Type = "oneshot";
            DynamicUser = true;
            LoadCredential = "push-token:${config.sops.secrets.GATUS_PUSH_TOKEN.path}";
            ExecStart = "${pushScript}/bin/gatus-push";
            NoNewPrivileges = true;
            PrivateTmp = true;
            PrivateDevices = true;
            ProtectHome = true;
            ProtectKernelTunables = true;
            ProtectKernelModules = true;
            ProtectProc = "invisible";
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
              "AF_UNIX"
            ];
          }
          // lib.optionalAttrs cfg.check.comin.enable {
            # comin gRPC socket 是 root:users 0770，DynamicUser 需要补 users 组。
            SupplementaryGroups = [ "users" ];
          };
      };

      systemd.timers.gatus-push = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "2min";
          OnUnitActiveSec = "1min";
          Persistent = true;
        };
      };
    })
  ];
}
