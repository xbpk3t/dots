# Host/home content loading (den class-directory layout).
#
# Host content lives in `<node>/_nixos|_darwin|_systemManager` and is attached
# to the host's OWN aspect (den.aspects.<host>), so host-aspects can project
# the homeManager half onto the primary user.
#
# Home content lives in `<node>/_homeManager`:
#   - OS hosts: forwarded by den.batteries.host-aspects on the primary user;
#   - sm: the same node aspect carries homeManager and the sm home resolves it;
#   - kind="home": this module imports it on the standalone home.
{
  den,
  inputs,
  lib,
  ...
}:
let
  inherit (import ../../lib/fleet/nodes.nix { inherit lib; }) hostNodes hasHome homeDir;
in
{
  den = {
    # systemManager is a native den host class but den does not pre-register it
    # in den.classes. Registering it makes the `_systemManager` key valid class
    # content instead of a nested aspect.
    classes.systemManager = {
      description = "system-manager (non-NixOS Linux) configuration";
    };

    aspects = lib.mapAttrs (_name: node: {
      includes = [ (den.batteries.import-tree node.path) ];
    }) hostNodes;

    schema.home.includes = [
      (
        {
          home,
          host ? null,
          ...
        }:
        lib.optionalAttrs
          (
            # A kind="home" node binds a classless synthetic host (den's rule);
            # sm homes bind their declared host and get the `_homeManager` half
            # through that host's aspect instead.
            (host == null || !(host ? class)) && hasHome home
          )
          {
            homeManager.imports = [ (inputs.import-tree (homeDir home)) ];
          }
      )
    ];
  };
}
