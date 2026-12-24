{
  config,
  pkgs,
  lib,
  mylib,
  selfProviderTemplateName ? "mihomo-self-provider.yaml",
  # NixOS/sm 的 sops-nix 渲染在 /run/secrets/rendered；HM 渲染在
  # ~/.config/sops-nix/secrets/rendered，由调用方显式传入。
  selfProviderPath ? "/run/secrets/rendered/${selfProviderTemplateName}",
  # 系统 DNS 不经过 TUN 时（如 PA 的 resolv.conf 归 Tailscale MagicDNS 管），
  # 用 SNI 嗅探补回域名，避免把被污染的 IP 原样交给代理。
  sniffer ? false,
  tunExcludeUids ? [ ],
  extraRules ? [ ],
  ...
}:
with lib;
let
  servers = mylib.fleet.singboxServers;

  # mihomo 只接受 configFile (路径)，不支持 native Nix settings。
  # config 在 eval 阶段用 builtins.toJSON 渲染（JSON 是 YAML 1.2 子集，
  # mihomo 的 YAML parser 直接接受），避免 pkgs.formats.yaml 的 IFD——
  # 否则从 x86_64-linux 跑 deploy-rs / nix eval 时，会去 build 一个
  # aarch64-darwin 的 YAML derivation，直接 platform mismatch。
  secrets = {
    uuid = config.sops.placeholder.PROXY_UUID;
    publicKey = config.sops.placeholder.PROXY_PUB_KEY;
    shortId = config.sops.placeholder.PROXY_ID;
    password = config.sops.placeholder.PROXY_PWD;
    clashSecret = config.sops.placeholder.PROXY_CLASH_SK;
  };

  outbounds = import ./outbounds.nix {
    inherit servers lib;
    inherit (secrets)
      uuid
      publicKey
      shortId
      password
      ;
  };

  anyDnsServers = [
    "223.5.5.5"
    "119.29.29.29"
  ];

  domesticDohServers = [
    "https://doh.pub/dns-query"
    "https://dns.alidns.com/dns-query"
  ];

  wildSources = lib.attrsets.mapAttrsToList (name: _: {
    name = lib.strings.toLower (lib.strings.removePrefix "SUB_" name);
    url = config.sops.placeholder.${name};
  }) (lib.attrsets.filterAttrs (name: _: lib.strings.hasPrefix "SUB_" name) config.sops.secrets);

  mkWildProvider = src: {
    type = "http";
    inherit (src) url;
    # provider 下载固定直连。不写的话订阅 GET 会匹配 MATCH,Manual 走代理，
    # 可能穿过已失效节点或绕回自身（EOF/TLS 错误）；只影响订阅下载，不影响节点流量。
    proxy = "DIRECT";
    path = "/var/lib/mihomo/providers/${src.name}.yaml";
    interval = 1800;
    health-check = {
      enable = true;
      url = "https://cp.cloudflare.com/generate_204";
      interval = 600;
    };
    override = {
      udp = true;
      skip-cert-verify = true;
    };
  };

  wildProviders = lib.listToAttrs (
    map (s: {
      inherit (s) name;
      value = mkWildProvider s;
    }) wildSources
  );
  wildNames = map (s: s.name) wildSources;
  configAttrset = {
    mode = "rule";
    log-level = "warning";
    ipv6 = true;
    external-controller = "0.0.0.0:9090";
    secret = secrets.clashSecret;
    external-ui = "${pkgs.zashboard}";
    mixed-port = 7890;
    allow-lan = false;
    bind-address = "127.0.0.1";

    tun = {
      enable = true;
      stack = "system";
      auto-route = true;
      auto-detect-interface = true;
      dns-hijack = [ "any:53" ];
    }
    // lib.optionalAttrs (tunExcludeUids != [ ]) {
      # derper 等 wildcard UDP 服务的回包按 UID 选路由；排除这些 UID，
      # 避免 STUN 回复被 mihomo 的 table 2022 接管。
      exclude-uid = tunExcludeUids;
    };

    dns = {
      enable = true;
      ipv6 = true;
      enhanced-mode = "fake-ip";
      fake-ip-range = "198.18.0.1/16";
      fake-ip-filter = [
        "*.lan"
        "*.local"
        # Mirrors the sing-box DNS rule: keep Tailscale control-plane names
        # out of FakeIP so tailscaled does not register through 198.18.x.x.
        "tailscale.com"
        "*.tailscale.com"
        "tailscale.io"
        "*.tailscale.io"
        "ts.net"
        "*.ts.net"
        # lucc.dev 自有服务别名：llm/rsshub/as 的 A 指向 tailnet IP，
        # 必须走真实 DNS + DIRECT，不能被 FakeIP/代理接管。
        "lucc.dev"
        "*.lucc.dev"
      ];
      nameserver-policy = {
        "+.tailscale.com" = anyDnsServers;
        "+.tailscale.io" = anyDnsServers;
        "+.ts.net" = anyDnsServers;
        "+.lucc.dev" = anyDnsServers;
      };
      default-nameserver = anyDnsServers;
      nameserver = domesticDohServers;
      # mihomo 自己的 DNS 查询是直连的：1.1.1.1/8.8.8.8 在大陆直连不可达，
      # 作 fallback 只会把解析拖到超时。订阅域用国内 DoH 已能解析（实测）。
      # provider 的 DIRECT 下载和代理节点域名也固定走国内 DoH。
      direct-nameserver = domesticDohServers;
      proxy-server-nameserver = domesticDohServers;
    };

    proxy-providers = {
      self = {
        type = "file";
        path = selfProviderPath;
        health-check = {
          enable = true;
          url = "https://cp.cloudflare.com/generate_204";
          interval = 60;
        };
      };
    }
    // wildProviders;

    proxy-groups = [
      {
        name = "Manual";
        type = "select";
        proxies = [
          "Self"
          "Wild"
          "Auto"
          "DIRECT"
        ];
      }
      {
        name = "Self";
        type = "url-test";
        use = [ "self" ];
        url = "https://cp.cloudflare.com/generate_204";
        interval = 300;
      }
      {
        name = "Wild";
        type = "url-test";
        use = wildNames;
        url = "https://cp.cloudflare.com/generate_204";
        interval = 3600;
      }
      {
        name = "Auto";
        type = "fallback";
        proxies = [
          "Self"
          "Wild"
          "DIRECT"
        ];
        url = "https://cp.cloudflare.com/generate_204";
        interval = 1800;
      }
    ];

    rules = [
      "IP-CIDR,127.0.0.0/8,DIRECT"
      "IP-CIDR,10.0.0.0/8,DIRECT"
      "IP-CIDR,172.16.0.0/12,DIRECT"
      "IP-CIDR,192.168.0.0/16,DIRECT"
      "IP-CIDR,100.64.0.0/10,DIRECT"
      "IP-CIDR,224.0.0.0/4,DIRECT"

      # SSH 避免回环（mihomo TUN 下的 SSH 流量走代理会导致循环依赖）
      "DST-PORT,22,DIRECT"

      # 代理节点 IP 直连（避免流量经代理再回连自己）
    ]
    ++ (map (s: "IP-CIDR,${s.server}/32,DIRECT,no-resolve") servers)
    ++ [
      "DOMAIN-SUFFIX,lucc.dev,DIRECT"

      "DOMAIN-SUFFIX,openai.com,Manual"
      "DOMAIN-SUFFIX,chatgpt.com,Manual"
      "DOMAIN-SUFFIX,grok.com,Manual"
      "DOMAIN-SUFFIX,github.com,Manual"
      "DOMAIN-SUFFIX,githubusercontent.com,Manual"
      "DOMAIN-SUFFIX,githubassets.com,Manual"
      "DOMAIN-SUFFIX,google.com,Manual"
      "DOMAIN-SUFFIX,youtube.com,Manual"
      "DOMAIN-SUFFIX,ytimg.com,Manual"
      "DOMAIN-SUFFIX,twimg.com,Manual"
      "DOMAIN-SUFFIX,docker.com,Manual"
      "DOMAIN-SUFFIX,linux.do,Manual"
      "DOMAIN-SUFFIX,cache.nixos.org,Manual"

      "DOMAIN-SUFFIX,cn,DIRECT"
      "DOMAIN-KEYWORD,-cn,DIRECT"

      "DOMAIN-SUFFIX,baidu.com,DIRECT"
      "DOMAIN-SUFFIX,taobao.com,DIRECT"
      "DOMAIN-SUFFIX,alipay.com,DIRECT"
      "DOMAIN-SUFFIX,qq.com,DIRECT"
      "DOMAIN-SUFFIX,weibo.com,DIRECT"
      "DOMAIN-SUFFIX,jd.com,DIRECT"
      "DOMAIN-SUFFIX,163.com,DIRECT"
      "DOMAIN-SUFFIX,netease.com,DIRECT"
    ]
    # 主机/角色策略（host 层通过 extraRules 注入）。
    # 必须放在 GEOIP/MATCH 之前：域名规则先匹配，否则会被 GEOIP,CN 抢先。
    ++ extraRules
    ++ [
      "GEOIP,CN,DIRECT"

      "DOMAIN-SUFFIX,local,DIRECT"
      "DOMAIN-SUFFIX,lan,DIRECT"

      "MATCH,Manual"
    ];
  }
  // lib.optionalAttrs sniffer {
    sniffer = {
      enable = true;
      force-dns-mapping = true;
      parse-pure-ip = true;
      override-destination = true;
      sniff = {
        HTTP.ports = [
          80
          "8080-8880"
        ];
        TLS.ports = [
          443
          8443
        ];
        QUIC.ports = [
          443
          8443
        ];
      };
    };
  };

  templatesContent = builtins.toJSON configAttrset;

  selfProviderContent = builtins.toJSON {
    inherit (outbounds) proxies;
  };
in
{
  inherit templatesContent selfProviderContent;
}
