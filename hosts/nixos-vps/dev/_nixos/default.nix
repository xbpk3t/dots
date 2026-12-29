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
    dagu = ports.daguWebPort;
  };

  uiMatchers = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: _: "	@ui_${name} host ${serviceDomains.devUi.${name}}") uiUpstreams
  );

  uiHandles = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: upstream: ''
      		handle @ui_${name} {
      			encode zstd gzip
      			reverse_proxy http://127.0.0.1:${toString upstream} {
      				header_up X-Forwarded-Proto {http.request.header.X-Forwarded-Proto}
      			}
      		}
    '') uiUpstreams
  );

  caddyfile = lib.replaceStrings [ "# __UI_MATCHERS__" "# __UI_HANDLES__" ] [ uiMatchers uiHandles ] (
    builtins.readFile ../Caddyfile
  );
in
{
  imports = [
    ../../_base/default.nix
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
        ];
      };

      gatus = {
        enable = true;
        # lucc.dev 已在 Resend 验证；用服务专用地址发信，收件人走全局身份邮箱。
        from = "Gatus <gatus@lucc.dev>";
      };
      # 稳定 UUID：`uuidgen` 生成一次后固定，避免 hostname/FQDN 变化导致重复注册。
      nezha.agent.uuid = "2fe2025b-cc20-4e43-b0dc-d9d24c31fbe4";
    };
  };

  # LUC-585：China client → agt Caddy → dev 的 kernel-TCP relay。
  # 用 host Caddy（不是 Docker 容器）避免容器启动时 tailnet IP 尚未就绪导致
  # `100.101.189.7:8082` bind 失败；`:8082` 全接口 + 防火墙只放行 tailscale0，
  # 再加 remote_ip 兜底。8080 保留给 qbittorrent（见 home.nix）；8081 是 gatus。
  # 3430 是 Magpie WebUI：Docker 发布到 tailnet IP 时走 userland-proxy，流量进 INPUT，
  # 因此必须在 tailscale0 放行，否则从 tailnet 访问表现为 TCP closed。
  # dagu UI 只绑 127.0.0.1 经 dev Caddy 的 dagu.lucc.dev 暴露；只有 coordinator gRPC 走 tailnet。
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    8082
    ports.magpiePort
    ports.daguCoordinatorPort
  ];

  services = {
    caddy = {
      enable = true;
      openFirewall = false;
      configFile = pkgs.writeText "Caddyfile" caddyfile;
    };

    # dev 是 Hydra 构建机且带 2G swap：保留默认 swap 门槛（10），让 swap 吸收
    # 构建峰值，避免 earlyoom 在 MemAvailable<10% 时先杀 nix.*。
    earlyoom.freeSwapThreshold = lib.mkForce 10;
  };

  # dev 是构建机；全局默认 2/2（nix-tools mkDefault），这里普通赋值保留手动构建 5/2。
  nix.settings = {
    max-jobs = 5;
    cores = 2;
  };
}
