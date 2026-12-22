# Tailnet-only UI domains hosted on dev, published through the agt Caddy relay
# (same path as llm/rsshub/as: DNS-only A -> agt tailnet IP, TLS + host routing
# on agt, then agt -> dev Caddy :8082 -> local service).
#
# Single source of truth consumed by:
#   - infra/stacks/homelab/cloudflare/lucc.dev/dns/terranix.nix (DNS records)
#   - hosts/nixos-vps/agt/_nixos/default.nix (ACME SANs + Caddy host lists)
#   - hosts/nixos-vps/dev/_nixos/default.nix (Caddy :8082 upstream routes)
#
# Keep Nix substituter / Hydra URLs out of this table: 43d9beb4 reverted those
# because DNS on the Nix critical path broke when mihomo cached stale answers.
let
  zone = "lucc.dev";
in
{
  inherit zone;
  devUi = {
    nezha = "nezha.${zone}";
    gatus = "gatus.${zone}";
  };
}
