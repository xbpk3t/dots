{ lib }:
let
  tailscale = import ../facts/tailscale.nix { inherit lib; };
in
{
  testRoleWs = {
    expr = tailscale.roleInfo "ws";
    expected = {
      tag = "tag:ws";
      secretName = "TAILSCALE_AUTH_KEY_WS";
      secretPath = "tailscale/auth_key_ws";
    };
  };

  testRoleVps = {
    expr = tailscale.roleInfo "vps";
    expected = {
      tag = "tag:vps";
      secretName = "TAILSCALE_AUTH_KEY_VPS";
      secretPath = "tailscale/auth_key_vps";
    };
  };

  testUnknownRoleRejected = {
    expr = (builtins.tryEval (tailscale.roleInfo "typo")).success;
    expected = false;
  };
}
