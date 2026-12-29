let
  zone = "lucc.dev";
in
{
  inherit zone;

  # 服务事实 SSOT：domain 为对外 fqdn，端口按服务语义命名。
  # ui = true 的服务参与 devUi（dev Caddy matcher / agt 证书 / Cloudflare DNS A 记录）。
  # publishedPort / containerPort / gatewayPort / httpPort 仅被 Caddyfile、compose 使用，这里登记为清单；
  # raw 文件不做模板化，改端口时需手动同步。
  services = {
    archon = {
      domain = "archon.${zone}";
      port = 3090;
      ui = true;
    };

    dagu = {
      domain = "dagu.${zone}";
      webPort = 8083;
      coordinatorPort = 50055;
      ui = true;
    };

    devCaddy = {
      port = 8082;
    };

    gatus = {
      domain = "gatus.${zone}";
      port = 8081;
      ui = true;
    };

    hydra = {
      port = 3000;
    };

    magpie = {
      domain = "llm.${zone}";
      publishedPort = 3431;
      containerPort = 3430;
      gatewayPort = 3425;
    };

    nezha = {
      domain = "nezha.${zone}";
      port = 8008;
      ui = true;
    };

    niks3 = {
      port = 5753;
    };

    openlist = {
      domain = "as.${zone}";
      httpPort = 5244;
    };

    rsshub = {
      domain = "rsshub.${zone}";
      httpPort = 1200;
    };
  };
}
