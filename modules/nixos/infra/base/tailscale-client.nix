{
  config,
  hostMeta,
  lib,
  pkgs,
  ...
}:
with lib;
let
  cfg = config.modules.networking.tailscale;
  tailscaleRoles = import ../../../../lib/meta/facts/tailscale.nix { inherit lib; };

  role =
    hostMeta.tailscale.role
      or (throw "modules.networking.tailscale: hostMeta.tailscale.role (ws|vps) is required on '${hostMeta.hostName}'");

  joinKey = tailscaleRoles.roleInfo role;

  hostnameFlag = "--hostname=${hostMeta.tailscale.hostname or hostMeta.hostName}";

  derperPolicyRoute = pkgs.writeShellApplication {
    name = "derper-policy-route";
    text = ''
      op=''${1:?add|del}
      uid="$(${pkgs.coreutils}/bin/id -u derper)"
      ${pkgs.iproute2}/bin/ip rule "$op" uidrange "$uid-$uid" lookup main priority 100 2>/dev/null || true
      ${pkgs.iproute2}/bin/ip -6 rule "$op" uidrange "$uid-$uid" lookup main priority 100 2>/dev/null || true
    '';
  };

  installDerperCerts = pkgs.writeShellApplication {
    name = "install-derper-certs";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      install -d -m 0750 -o root -g derper ${cfg.derper.certDir}
      install -m 0640 -o root -g derper /var/lib/acme/${cfg.derper.domain}/fullchain.pem ${cfg.derper.certDir}/${cfg.derper.domain}.crt
      install -m 0640 -o root -g derper /var/lib/acme/${cfg.derper.domain}/key.pem ${cfg.derper.certDir}/${cfg.derper.domain}.key
    '';
  };
in
{

  options.modules.networking.tailscale = {
    enable = mkEnableOption "Tailscale client (WireGuard-based mesh VPN) on this host";

    exitNode = mkEnableOption "Advertise this host as a Tailscale exit node";

    peerRelay = {
      enable = mkEnableOption "Tailscale peer relay server (UDP)";

      port = mkOption {
        type = types.port;
        default = 40000;
        description = "UDP port for peer relay traffic (must be reachable from tailnet peers).";
      };

      staticEndpoints = mkOption {
        type = types.listOf types.str;
        default = lib.optional (
          hostMeta ? publicIpv4
        ) "${hostMeta.publicIpv4}:${toString cfg.peerRelay.port}";
        description = "Static ip:port endpoints advertised for the peer relay. Needed behind EIP/NAT where auto-discovery only sees private addresses.";
      };
    };

    derper = {
      enable = mkEnableOption "Tailscale DERP server on this host";

      domain = mkOption {
        type = types.str;
        default = hostMeta.derper.domain or "";
        description = "Public domain name for this DERP node (from hostMeta.derper.domain).";
      };

      port = mkOption {
        type = types.port;
        default = 10043;
        description = "DERP TCP port (non-443) to listen on.";
      };

      stunPort = mkOption {
        type = types.port;
        default = 10078;
        description = "STUN UDP port to listen on.";
      };

      acmeEmail = mkOption {
        type = types.str;
        default = "";
        description = "Email for ACME account registration.";
      };

      dnsProvider = mkOption {
        type = types.str;
        default = "cloudflare";
        description = "ACME DNS-01 provider (e.g. cloudflare).";
      };

      acmeEnvironmentFile = mkOption {
        type = types.str;
        default = config.sops.secrets.ACME_CF_ENV.path;
        description = "Path to ACME DNS-01 environment file.";
      };

      certDir = mkOption {
        type = types.str;
        default = "/var/lib/derper/certs";
        description = "Directory containing DERP TLS cert and key (hostname.crt/key).";
      };
    };
  };

  config = mkMerge [
    (mkIf cfg.enable {
      environment.systemPackages = [
        pkgs.tailscale
      ];

      services.tailscale = {
        enable = true;
        package = pkgs.tailscale;
        openFirewall = true;
        authKeyFile = mkDefault (
          if config ? sops then config.sops.secrets.${joinKey.secretName}.path else null
        );
        # 多角色：基础 client；exitNode 开启时提升为 "server"（开 ip_forward，exit node 必备）。
        # 纯 if（求值期）而非 mkIf（合并期）：mkIf false 会 fallback 到 NixOS 默认 "none"，
        # 丢掉 client 语义（rp_filter strict）——只开 enable 的 host 会回归。
        # 用 if 显式二选一：exitNode → server，否则 client。
        useRoutingFeatures = if cfg.exitNode then "server" else "client";
        # extraUpFlags 覆盖首次 join / auth key 过期后的重新认证；
        # extraSetFlags 由 tailscaled-set oneshot 在 autoconnect 之后执行，幂等。
        extraUpFlags = [ hostnameFlag ] ++ lib.optional cfg.exitNode "--advertise-exit-node";
        extraSetFlags = [
          hostnameFlag
        ]
        ++ lib.optionals (cfg.peerRelay.enable && cfg.peerRelay.staticEndpoints != [ ]) [
          "--relay-server-static-endpoints=${lib.concatStringsSep "," cfg.peerRelay.staticEndpoints}"
        ];
        # peer relay：nixpkgs 通过 tailscaled-set oneshot 执行
        # `tailscale set --relay-server-port`；openFirewall=true 时自动放行该 UDP 端口。
        relayServerPort = mkIf cfg.peerRelay.enable cfg.peerRelay.port;
      };

      # exit node 转发：只有 nftables 后端的 firewall 会过滤 FORWARD
      # （filterForward + forward-allow，policy drop），需要显式放行
      # tailscale0；iptables 后端默认 FORWARD ACCEPT，不需要额外规则。
      # nixpkgs 的 useRoutingFeatures="server" 只打开 ip_forward，两种情况
      # 都不会自动加防火墙规则。
      networking.firewall.extraForwardRules =
        lib.mkIf (cfg.exitNode && config.networking.firewall.backend == "nftables")
          ''
            iifname "tailscale0" accept
          '';

      environment.shellAliases = {
        tss = "tailscale";
      };
    })

    (mkIf (cfg.enable && config ? sops) {
      sops.secrets.${joinKey.secretName} = {
        key = joinKey.secretPath;
        mode = "0400";
        owner = "root";
        group = "root";
      };
    })

    (mkIf cfg.derper.enable {
      assertions = [
        {
          assertion = cfg.derper.acmeEmail != "";
          message = "modules.networking.tailscale.derper.acmeEmail must be set when derper is enabled.";
        }
        {
          assertion = cfg.derper.domain != "" && cfg.derper.domain == (hostMeta.derper.domain or "");
          message = "modules.networking.tailscale.derper.domain must be non-empty and match hostMeta.derper.domain.";
        }
      ];

      users.groups.derper = { };
      users.users.derper = {
        isSystemUser = true;
        group = "derper";
      };

      services.tailscale = {
        enable = true;

        derper = {
          enable = true;
          domain = cfg.derper.domain;
          port = cfg.derper.port;
          stunPort = cfg.derper.stunPort;
          # 防白嫖：使用 tailscale 客户端鉴权（等价 DERP_VERIFY_CLIENTS=true）
          verifyClients = true;
          configureNginx = false;
          openFirewall = false;
        };
      };

      networking.firewall.allowedTCPPorts = [ cfg.derper.port ];
      networking.firewall.allowedUDPPorts = [ cfg.derper.stunPort ];

      security.acme.acceptTerms = mkDefault true;

      security.acme.certs."${cfg.derper.domain}" = {
        email = cfg.derper.acmeEmail;
        dnsProvider = cfg.derper.dnsProvider;
        environmentFile = cfg.derper.acmeEnvironmentFile;
        reloadServices = [ "tailscale-derper.service" ];
        postRun = lib.getExe installDerperCerts;
      };

      systemd.services = {
        tailscale-derper.serviceConfig = {
          DynamicUser = mkForce false;
          User = "derper";
          Group = "derper";

          ExecStartPre = [ "+${lib.getExe installDerperCerts}" ];

          ExecStart = mkForce ''
            ${lib.getExe' config.services.tailscale.derper.package "derper"} \
              -a :${toString cfg.derper.port} \
              -c /var/lib/derper/derper.key \
              -stun-port ${toString cfg.derper.stunPort} \
              -hostname=${cfg.derper.domain} \
              -certmode=manual \
              -certdir=${cfg.derper.certDir} \
              -verify-clients \
              -http-port=-1
          '';
        };

        tailscale-derper = {
          requires = [ "acme-${cfg.derper.domain}.service" ];
          after = [
            "acme-${cfg.derper.domain}.service"
          ]
          ++ lib.optional config.services.mihomo.enable "derper-policy-route.service";
        };
      }
      // lib.optionalAttrs config.services.mihomo.enable {
        # mihomo 的 policy routing（table 2022）会接管 wildcard UDP socket 的源地址选择。
        # derper 的 STUN listener 绑定 [::]:stunPort，回包按 UID 选路由时会走 Meta，
        # 导致客户端收不到 STUN 响应（TCP DERP 不受影响）。给 derper UID 加高优先级
        # 规则，强制走 main 表（ens5），保留 mihomo 对其他流量的接管。
        derper-policy-route = {
          description = "Route derper packets outside mihomo TUN";
          wantedBy = [ "multi-user.target" ];
          after = [
            "network.target"
            "mihomo.service"
          ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${derperPolicyRoute}/bin/derper-policy-route add";
            ExecStop = "${derperPolicyRoute}/bin/derper-policy-route del";
          };
        };
      };

    })
  ];
}
