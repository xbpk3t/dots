# Host/home content loading (den class-directory layout).
#
# OS hosts: den.batteries.import-tree scans the node directory for class
# directories (`_nixos/`, `_darwin/`, `_systemManager/`) and attaches their
# modules to the matching class.
#
# Home content stays at `<node>/home.nix` (not `_homeManager/`):
#   - OS hosts: attached to the user aspect (modules/den/users.nix,
#     provides.<host>.homeManager) and forwarded by den's home-env battery;
#   - standalone homes (sm and kind="home"): attached to the homeManager class
#     here.
{ den, lib, ... }:
{
  den = {
    # systemManager is a native den host class but den does not pre-register it
    # in den.classes. Registering it makes the `_systemManager` key valid class
    # content instead of a nested aspect.
    classes.systemManager = {
      description = "system-manager (non-NixOS Linux) configuration";
    };

    schema.host.includes = [
      ({ host, ... }: den.batteries.import-tree host.path)
    ];

    schema.home.includes = [
      (
        { home, ... }:
        lib.optionalAttrs (builtins.pathExists (home.path + "/home.nix")) {
          homeManager.imports = [ (home.path + "/home.nix") ];
        }
      )
    ];
  };
}
