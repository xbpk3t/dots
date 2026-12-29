{ lib }:
let
  svc = import ../facts/svc.nix;
in
{
  # ui = true 的服务名 -> fqdn；dev Caddy、agt 证书、Cloudflare DNS 共用。
  devUi = lib.mapAttrs (_: service: service.domain) (
    lib.filterAttrs (_: service: service.ui or false) svc.services
  );

  url = name: "https://${svc.services.${name}.domain}";
}
