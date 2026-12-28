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
    archon = "archon.${zone}";
    dagu = "dagu.${zone}";
  };
}
