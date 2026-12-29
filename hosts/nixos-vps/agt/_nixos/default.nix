{
  config,
  lib,
  globals,
  mail,
  mylib,
  pkgs,
  ...
}:
let
  inherit (globals.networking) nameservers;
  linuxFonts = (import ../../../../modules/fonts.nix { inherit pkgs; }).linux;
  devIp = mylib.fleet.nodes."nixos-vps-dev".tailscale.ip;
  inherit (mylib) svc;
  magpieDomain = svc.services.magpie.domain;
  extraUiHosts = lib.attrValues mylib.svcView.devUi;
  caddyfile =
    lib.replaceStrings
      [
        "dev-tailnet-ip"
        "ui-site-placeholder.invalid"
        "ui-host-placeholder.invalid"
      ]
      [
        devIp
        (lib.concatStringsSep ", " extraUiHosts)
        (lib.concatStringsSep " " extraUiHosts)
      ]
      (builtins.readFile ../Caddyfile);
in
{
  imports = [
    ../../_base/default.nix
  ];

  assertions = [
    {
      assertion = !(config.systemd.slices."user".sliceConfig ? MemoryHigh);
      message = "agt: user.slice must not set MemoryHigh (4G memory pressure loops; LUC-562); use MemoryMax/MemorySwapMax only.";
    }
  ];

  modules = {
    os = {
      memwatch.enable = true;
      vm.docker.enable = false;
    };

    networking = {
      tailscale = {
        derper = {
          enable = true;
          acmeEmail = mail;
        };
        # Mac（对称 NAT）↔ hermes 打洞失败后，用 agt（上海）做低延迟 peer relay，
        # 避免回退到绕美国的 DERP(lax/sfo)。使用侧授权见
        # infra/stacks/homelab/tailscale/tailnet/terranix.nix 的 grants（tailscale.com/cap/relay）。
        peerRelay.enable = true;
      };
      mihomo-client = {
        enable = true;
        # derper 的 STUN 回包是 wildcard UDP，源地址选择会被 mihomo TUN 接管；
        # 把 derper 的 UID 排除出 auto-route。
        tunExcludeUids = [ config.users.users.derper.uid ];
      };
    };

    infra = {
      nezha.agent.uuid = "5b8a9ab4-6ed8-4e5d-9c45-03425b6b4644";

      comin = {
        # sshd/tailscaled 基线由模块固定加上，这里只声明本机增量。
        extraHealthUnits = [
          "nezha-agent.service"
          "tailscale-derper.service"
          "caddy.service"
        ];
      };
    };
  };

  networking.firewall = {
    interfaces.tailscale0.allowedTCPPorts = [
      80
      443
    ];
  };
  security.acme.certs."${magpieDomain}" = {
    email = mail;
    dnsProvider = "cloudflare";
    environmentFile = config.sops.secrets.ACME_CF_ENV.path;
    extraDomainNames = [
      svc.services.rsshub.domain
      svc.services.openlist.domain
    ]
    ++ extraUiHosts;
    group = "caddy";
    reloadServices = [ "caddy.service" ];
    # agt 的 mihomo TUN 会劫持 53 端口，lego 的权威 NS 传播检查对新域名会读到
    # 负缓存 NXDOMAIN；Cloudflare TXT 实测 ~4s 生效，直接固定等 10s 再验证。
    extraLegoFlags = [
      "--dns.propagation.wait"
      "10s"
    ];
  };

  systemd = {
    # 首次启动时 Caddy 不能早于证书；acme-<cert>.service 由 security.acme 生成。
    services.caddy = {
      after = [ "acme-${magpieDomain}.service" ];
      wants = [ "acme-${magpieDomain}.service" ];

      serviceConfig = mylib.systemdHardening // {
        MemoryHigh = "192M";
        MemoryMax = "256M";
        OOMScoreAdjust = -500;
        Restart = lib.mkForce "always";
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];
        AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
      };
    };

    services.nix-daemon.serviceConfig = {
      MemoryHigh = "1200M";
      MemoryMax = "2000M";
      MemorySwapMax = "1G";
    };

    slices."user".sliceConfig = {
      MemoryMax = "2900M";
      MemorySwapMax = "1G";
    };
  };

  services = {
    caddy = {
      enable = true;
      openFirewall = false;
      configFile = pkgs.writeText "Caddyfile" caddyfile;
    };

    # 上海 VPS 上 1.1.1.1/8.8.8.8 的 DoT 不可达；改用国内 DNS + 明文 53，
    # 让 mihomo TUN 的 dns-hijack(any:53) 接管解析。
    resolved.settings.Resolve = {
      # globals 里的 IPv6 resolver 在 Shanghai 不可达，只取 IPv4。
      DNS = lib.mkForce (lib.filter (n: !(lib.hasInfix ":" n)) nameservers);
      DNSOverTLS = lib.mkForce "no";
    };
  };

  # 固定 derper UID，供 mihomo exclude-uid 使用；当前自动分配就是 993。
  users.users.derper.uid = 993;

  fonts = {
    fontconfig.enable = true;
    packages = linuxFonts;
  };
}
