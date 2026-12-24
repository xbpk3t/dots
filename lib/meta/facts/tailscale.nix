{ lib }:
let
  roles = {
    ws = {
      tag = "tag:ws";
      secretName = "TAILSCALE_AUTH_KEY_WS";
      secretPath = "tailscale/auth_key_ws";
    };
    vps = {
      tag = "tag:vps";
      secretName = "TAILSCALE_AUTH_KEY_VPS";
      secretPath = "tailscale/auth_key_vps";
    };
  };

  roleInfo =
    role:
    roles.${role}
      or (throw "tailscale: unknown role '${role}' (expected: ${lib.concatStringsSep " | " (lib.attrNames roles)})");
in
{
  inherit roles roleInfo;
}
