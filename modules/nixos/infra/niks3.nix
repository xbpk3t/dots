{
  config,
  inputs,
  lib,
  mylib,
  ...
}:
let
  infraFacts = import ../../../infra/facts.nix;
  ports = import ../../../lib/meta/facts/infra-ports.nix;

  cfg = config.modules.infra.niks3;
  cache = mylib.nixCacheSettings;
in
{
  imports = [ inputs.niks3.nixosModules.niks3 ];

  options.modules.infra.niks3 = {
    enable = lib.mkEnableOption "niks3 S3-backed binary cache";

    port = lib.mkOption {
      type = lib.types.port;
      default = ports.niks3Port;
      defaultText = lib.literalExpression "ports.niks3Port";
      description = ''
        HTTP port of the niks3 server (socket-activated). 与 host 侧
        substituter 用的是同一个常量（lib/nix-cache-settings.nix）。
      '';
    };

    publicUrl = lib.mkOption {
      type = lib.types.str;
      default = cache.niks3Url;
      description = ''
        URL hosts use as a substituter. Tailnet-only by design (a DNS-only A
        record pointing at dev's tailnet IP); the R2 bucket itself is private,
        reads go through niks3's read proxy.
      '';
    };

    bucket = lib.mkOption {
      type = lib.types.str;
      default = "dots-cache";
      description = "R2 bucket holding NARs and narinfos.";
    };

    gcOlderThan = lib.mkOption {
      type = lib.types.str;
      default = "720h";
      description = ''
        Retention for cached closures. 30 days covers several rollbacks without
        letting R2 usage grow unbounded (free tier is 10 GB).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.niks3 = {
      enable = true;
      httpAddr = "0.0.0.0:${toString cfg.port}";
      cacheUrl = cfg.publicUrl;

      s3 = {
        endpoint = infraFacts.cloudflare.r2_endpoint;
        inherit (cfg) bucket;
        region = "auto";
        useSSL = true;
        accessKeyFile = config.sops.secrets.NIKS3_S3_AK.path;
        secretKeyFile = config.sops.secrets.NIKS3_S3_SK.path;
      };

      apiTokenFile = config.sops.secrets.NIKS3_API_TOKEN.path;
      signKeyFiles = [ config.sops.secrets.NIKS3_SIGN_KEY.path ];

      readProxy.enable = true;

      abortIncompleteUploadsDays = 0;

      gc = {
        enable = true;
        olderThan = cfg.gcOlderThan;
        schedule = "daily";
      };
    };

    # R2 的生命周期规则需要 GetLifecycleConfiguration/PutLifecycleConfiguration，
    # 现有 R2 token 没这两个权限；用模块自己的 option 关掉这条 backstop
    # （0 = 不安装规则，也不刷 warning），而不是注入一个不存在的环境变量。

    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];

    # 四个 secret 用同一份 owner/mode：niks3 服务自己读。
    # NIKS3_S3_AK/SK 与 CF_R2_AK/SK 是同一个 sops key，但后者是 owner=luck
    # 的 user secret（0400），niks3 用户读不到；sops-nix 每个 secret 一个文件。
    sops.secrets =
      lib.mapAttrs
        (_: key: {
          inherit key;
          owner = "niks3";
          group = "niks3";
          mode = "0400";
        })
        {
          NIKS3_S3_AK = "cf/r2/ak";
          NIKS3_S3_SK = "cf/r2/sk";
          NIKS3_API_TOKEN = "niks3/api_token";
          NIKS3_SIGN_KEY = "niks3/sign_key";
        };
  };
}
