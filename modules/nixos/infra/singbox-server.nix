{
  config,
  hostMeta,
  lib,
  mylib,
  userMeta,
  ...
}:
with lib;
let
  cfg = config.modules.infra.singbox-server;
  port = singbox.vlessPort;
  handshakeServer = "www.bing.com";
  singbox = hostMeta.singbox or { };
  hy2Enabled = singbox ? hy2;
  hy2Domain = singbox.hy2.domain;
  hy2Port = singbox.hy2.port;
  vmessEnabled = singbox ? vmessWs;
  vmessDomain = singbox.vmessWs.domain;
  vmessPort = singbox.vmessWs.port;
  vmessPath = singbox.vmessWs.path;
  tuicEnabled = singbox ? tuic;
  tuicDomain = singbox.tuic.domain;
  tuicPort = singbox.tuic.port;
  tuicCongestionControl = singbox.tuic.congestionControl;
  anytlsEnabled = singbox ? anytls;
  anytlsDomain = singbox.anytls.domain;
  anytlsPort = singbox.anytls.port;
  anytlsAlpn = singbox.anytls.alpn;
  acmeDomains =
    optional hy2Enabled hy2Domain
    ++ optional vmessEnabled vmessDomain
    ++ optional tuicEnabled tuicDomain
    ++ optional anytlsEnabled anytlsDomain;
  # 每个域名对应的 acme ensure unit：它负责在 lego 真正签发前先落地
  # self-signed 证书文件。sing-box 冷启动必须排在这些 unit 之后。
  acmeServices = map (domain: "acme-${domain}.service") acmeDomains;
  inherit (userMeta) mail;
in
{
  options.modules.infra.singbox-server = {
    enable = mkEnableOption "sing-box server (Reality)";
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = hostMeta ? singbox;
        message = "modules.infra.singbox-server requires hostMeta.singbox in the fleet registry.";
      }
    ];

    systemd.services.sing-box = {
      after = acmeServices;
      wants = acmeServices;
      serviceConfig = mylib.systemdHardening // {
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
          "AF_NETLINK"
        ];
        UMask = "0077";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
      };
    };

    services.sing-box = {
      enable = true;
      settings = {
        log = {
          level = "info";
        };

        inbounds = [
          {
            type = "vless";
            tag = "vless-reality";
            listen = "::";
            listen_port = port;

            users = [
              {
                uuid = {
                  _secret = config.sops.secrets.PROXY_UUID.path;
                };
                flow = "xtls-rprx-vision";
              }
            ];

            tls = {
              enabled = true;
              server_name = handshakeServer;

              reality = {
                enabled = true;

                handshake = {
                  server = handshakeServer;
                  server_port = 443;
                };

                private_key = {
                  _secret = config.sops.secrets.PROXY_PRI_KEY.path;
                };

                short_id = [
                  { _secret = config.sops.secrets.PROXY_ID.path; }
                ];
              };
            };
          }
        ]
        ++ lib.optionals vmessEnabled [
          {
            type = "vmess";
            tag = "vmess-ws-tls";
            listen = "::";
            listen_port = vmessPort;

            users = [
              {
                name = "default";
                uuid = {
                  _secret = config.sops.secrets.PROXY_UUID.path;
                };
                alterId = 0;
              }
            ];

            tls = {
              enabled = true;
              server_name = vmessDomain;
              certificate_path = "/var/lib/acme/${vmessDomain}/fullchain.pem";
              key_path = "/var/lib/acme/${vmessDomain}/key.pem";
            };

            transport = {
              type = "ws";
              path = vmessPath;
            };
          }
        ]
        ++ lib.optionals hy2Enabled [
          {
            type = "hysteria2";
            tag = "hy2";
            listen = "::";
            listen_port = hy2Port;

            users = [
              {
                password = {
                  _secret = config.sops.secrets.PROXY_PWD.path;
                };
              }
            ];

            tls = {
              enabled = true;
              server_name = hy2Domain;
              alpn = [ "h3" ];
              certificate_path = "/var/lib/acme/${hy2Domain}/fullchain.pem";
              key_path = "/var/lib/acme/${hy2Domain}/key.pem";
            };
          }
        ]
        ++ lib.optionals tuicEnabled [
          {
            type = "tuic";
            tag = "tuic";
            listen = "::";
            listen_port = tuicPort;

            users = [
              {
                name = "default";
                uuid = {
                  _secret = config.sops.secrets.PROXY_UUID.path;
                };
                password = {
                  _secret = config.sops.secrets.PROXY_PWD.path;
                };
              }
            ];

            congestion_control = tuicCongestionControl;
            zero_rtt_handshake = false;
            heartbeat = "10s";
            tls = {
              enabled = true;
              server_name = tuicDomain;
              alpn = [ "h3" ];
              certificate_path = "/var/lib/acme/${tuicDomain}/fullchain.pem";
              key_path = "/var/lib/acme/${tuicDomain}/key.pem";
            };
          }
        ]
        ++ lib.optionals anytlsEnabled [
          {
            type = "anytls";
            tag = "anytls";
            listen = "::";
            listen_port = anytlsPort;

            users = [
              {
                name = "default";
                password = {
                  _secret = config.sops.secrets.PROXY_PWD.path;
                };
              }
            ];

            tls = {
              enabled = true;
              server_name = anytlsDomain;
              alpn = anytlsAlpn;
              certificate_path = "/var/lib/acme/${anytlsDomain}/fullchain.pem";
              key_path = "/var/lib/acme/${anytlsDomain}/key.pem";
            };
          }
        ];

        outbounds = [
          {
            type = "direct";
            tag = "direct";
          }
        ];

        route = {
          rules = [
            { outbound = "direct"; }
          ];
        };
      };
    };

    networking.firewall.allowedTCPPorts = [
      port
    ]
    ++ lib.optionals vmessEnabled [ vmessPort ]
    ++ lib.optionals anytlsEnabled [ anytlsPort ];
    networking.firewall.allowedUDPPorts =
      lib.optionals hy2Enabled [ hy2Port ] ++ lib.optionals tuicEnabled [ tuicPort ];

    # lego 5.5.1 的 DNS-01 校验默认连递归解析器一起查；systemd-resolved
    # 会缓存 Cloudflare 在创建 TXT 之前查询 _acme-challenge 得到的 NXDOMAIN
    # （lucc.dev 的 SOA minimum 是 1800s），导致 TXT 已生效但校验仍失败。
    # 只保留权威 NS 校验：ACME CA 最终看到的也是权威数据。
    # 只作用于本模块的证书，不污染同机其他证书。
    security.acme = {
      acceptTerms = mkDefault true;
      certs = genAttrs acmeDomains (_domain: {
        email = mail;
        dnsProvider = "cloudflare";
        environmentFile = config.sops.secrets.ACME_CF_ENV.path;
        group = "sing-box";
        reloadServices = [ "sing-box.service" ];
        extraLegoFlags = [ "--dns.propagation.disable-rns" ];
      });
    };
  };
}
