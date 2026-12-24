let
  httpBase = 20000;

  mk =
    id:
    if !(builtins.isInt id) || id < 1 || id > 9999 then
      throw "ports.mk: id must be an int in 1..9999, got ${toString id}"
    else
      {
        inherit id;
        http = httpBase + id;
        derived = true;
      };

  legacy =
    {
      id,
      http,
      note ? null,
    }:
    if !(builtins.isInt id) then
      throw "ports.legacy: id must be an int"
    else if !(builtins.isInt http) then
      throw "ports.legacy: http must be an int"
    else
      {
        inherit id http;
        derived = false;
      }
      // (if note == null then { } else { inherit note; });
in
{
  inherit mk legacy;

  rsshub = legacy {
    id = 120;
    http = 1200;
    note = "RSSHub；Caddyfile upstream 引用";
  };

  openlist = legacy {
    id = 524;
    http = 5244;
    note = "OpenList；Caddyfile upstream 引用";
  };

  llm-retired-8090 = legacy {
    id = 809;
    http = 8090;
    note = "已退役：旧 LLM 网关端口";
  };

  llm-retired-20228 = legacy {
    id = 811;
    http = 20228;
    note = "已退役：9router";
  };

  llm-retired-2260 = legacy {
    id = 812;
    http = 2260;
    note = "已退役：resin";
  };

  llm-retired-8317 = legacy {
    id = 813;
    http = 8317;
    note = "已退役：cpa";
  };

  magpie-web = legacy {
    id = 814;
    http = 3431;
    note = "Magpie WebUI + /v1（llm.lucc.dev upstream）；compose 发布 3431:3430，Caddy 反代 127.0.0.1:3431。tailnet 监听口 3430 见 lib/meta/facts/infra-ports.nix";
  };

  magpie-gateway = legacy {
    id = 815;
    http = 3425;
    note = "Magpie gateway（loopback 调试）";
  };

  dev-caddy-upstream = legacy {
    id = 900;
    http = 8082;
    note = "dev 的 Caddy 监听口；agt 的 Caddyfile 通过 tailnet 反代到这里";
  };
  # 端口值 SSOT 在 infra-ports.nix（serve.port / Caddy uiUpstreams 都引用它）；
  # 这里只登记注册表行，避免同一端口号存两份。
  archon = legacy {
    id = 901;
    http = (import ./infra-ports.nix).archonServePort;
    note = "Archon serve Web console；dev Caddy 反代 127.0.0.1:${toString (import ./infra-ports.nix).archonServePort}";
  };
}
