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
  inherit (import ../../lib/fleet/nodes.nix { inherit lib; }) nodes hostClassOf;
  hostNodes = lib.filterAttrs (_: node: hostClassOf node.kind != null) nodes;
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
        { home, ... }:
        lib.optionalAttrs
          (
            # sm homes resolve the node aspect's homeManager key; only
            # kind="home" nodes need this provider.
            !(builtins.pathExists (home.path + "/_systemManager"))
            && builtins.pathExists (home.path + "/_homeManager/home.nix")
          )
          {
            homeManager.imports = [ (inputs.import-tree (home.path + "/_homeManager")) ];
          }
      )
    ];
  };
}
