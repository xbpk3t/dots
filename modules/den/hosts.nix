# den.hosts / den.homes from hosts/**/meta.nix.
#
# Core idea (see LUC-645): meta.nix IS the host entity. We do not translate it
# into a second declaration shape — the node attrset produced by
# lib/fleet/nodes.nix is assigned verbatim to `den.hosts.<system>.<name>`, so
# `host.tailscale.ip` and `meta.tailscale.ip` are the same value at the same
# path. There is no intermediate field whitelist: adding a field to meta.nix
# needs no change here.
#
# What den needs that meta.nix must not carry (derived from the path / kind):
#   - `system`: registry key          -> den.hosts.<system>.<name>
#   - `name` / `hostName`: registry key (nodes.nix already derives both)
#   - `class`: from kind (nixos | darwin | systemManager)
#   - `aspect`: defaults to den.aspects.<name>, so it is left unset
#
# sm (system-manager) is split into two den entities (S2 decision):
#   den.hosts.<sys>.<name>        class = "systemManager" -> systemConfigs.<name>
#   den.homes.<sys>."<user>@<name>"                        -> homeConfigurations."<user>@<name>"
# That replaces the old single node with two outputs plus hand-written pairing.
{ lib, ... }:
let
  inherit (import ../../lib/fleet/nodes.nix { inherit lib; })
    nodes
    hostClassOf
    hasHome
    ;

  # The fleet's primary human user comes from globals.identity (lib/globals.nix),
  # never from meta.nix. The same values back the typed
  # `den.schema.conf.globals` option (modules/den/globals.nix), so aspects and
  # this file cannot drift. Additional users come from meta.nix `users.<name>`.
  primaryUser = (import ../../lib/globals.nix).identity.user.username;

  # Nodes that produce an OS-class configuration (nixos / darwin / sm).
  hostNodes = lib.filterAttrs (_: node: hostClassOf node.kind != null) nodes;

  # Nodes that only produce a standalone Home Manager configuration.
  # Home-only nodes plus sm nodes: both need a standalone home entity
  # (S2 decision: sm = systemConfigs.<name> + homeConfigurations.<user>@<name>).
  # sm's home.nix is the Home Manager entry point for that machine.
  homeOnlyNodes = lib.filterAttrs (_: node: node.kind == "home") nodes;
  smNodesWithHome = lib.filterAttrs (_: node: node.kind == "sm" && hasHome node) nodes;
  standaloneHomeNodes = homeOnlyNodes // smNodesWithHome;

  # The fleet's single human user. `globals.identity.user.username` is the
  # source of truth (flake.nix); meta.nix must not repeat it.
  defaultUser = primaryUser;

  # meta.nix already carries `system`, so group by it instead of hardcoding
  # the supported system list.
  bySystem = lib.groupBy (node: node.system) (lib.attrValues hostNodes);

  # Home Manager presence per user.
  #
  # Convention (unchanged from the legacy path):
  #   primary user -> hosts/<family>/<machine>/home.nix   (the existing chain)
  #   other users  -> home/<user>/default.nix             (shared, user-scoped)
  # A user with no file simply gets no `homeManager` class on that host, so
  # den never registers an empty home-manager.users.<n>.
  homeContentFor =
    node: user:
    if user == primaryUser then
      builtins.pathExists (node.path + "/_homeManager/home.nix")
    else
      builtins.pathExists (../../home + "/${user}/default.nix");

  # The primary user is always present; meta.nix `users` ADDS accounts, it does
  # not replace the primary one.
  usersFor =
    node: if node.kind == "sm" then { } else { ${primaryUser} = { }; } // (node.users or { });

  mkHostEntry =
    node:
    let
      users = usersFor node;
    in
    (removeAttrs node [ "kind" ])
    // {
      class = hostClassOf node.kind;
      # den's `users` attrset: the primary user by default, or `meta.users`.
      #
      # `classes` is per host because HM presence is host-scoped: a user with
      # no home content on this node must not register an empty home. The
      # user-wide default lives in den.users (modules/den/users.nix); this
      # per-host value forces it off where there is no home.nix.
      #
      # systemManager (S2): the HOME is a separate den.homes entity, and the sm
      # system config has no user account of its own (legacy lib/mkHost.nix's
      # mkSmSystem passes system-modules only, no users). Declaring users here
      # would make den emit users.users.<n> into the system-manager config,
      # which has no `group` to satisfy the assertion.
      users = lib.mapAttrs (
        user: userCfg:
        userCfg
        // {
          classes = if homeContentFor node user then [ "homeManager" ] else lib.mkForce [ ];
        }
      ) users;
    }
    // lib.optionalAttrs (node.kind == "nixos" && ((node.wsl or { }).enable or false)) {
      # den's wsl class imports NixOS-WSL and routes wsl.*; primary-user then
      # sets wsl.defaultUser. meta.nix owns the `wsl.enable` marker.
      wsl.enable = true;
    };

  hostsBySystem = lib.mapAttrs (
    _: list: lib.listToAttrs (map (node: lib.nameValuePair node.name (mkHostEntry node)) list)
  ) bySystem;

  # Home-only nodes: a standalone home named "<user>@<host>" so it can reach
  # the host's facts and (when the host is declared) its osConfig.
  homesBySystem = lib.groupBy (node: node.system) (lib.attrValues standaloneHomeNodes);

  mkHomeEntry =
    node:
    (removeAttrs node [ "kind" ])
    // {
      class = "homeManager";
      userName = (node.users or { }).primary or defaultUser;
    };

  homesFlat = lib.mapAttrs (
    _: list:
    lib.listToAttrs (
      map (
        node:
        lib.nameValuePair "${(node.users or { }).primary or defaultUser}@${node.name}" (mkHomeEntry node)
      ) list
    )
  ) homesBySystem;
in
# Single `den` attrset: statix's repeated_keys rule flags `den.x` / `den.y`
# spelled separately.
{
  den = {
    # den.hosts.<system>.<name> = <node>. Values are the meta.nix attrset
    # verbatim (minus `kind`, which den does not know about).
    hosts = hostsBySystem;

    # Standalone homes: kind = "home" nodes, plus sm nodes (S2: a sm node
    # produces both a system config and a home).
    homes = homesFlat;

    # Walk exactly the systems that actually have nodes; adding a host on a new
    # platform needs no edit here.
    systems = lib.unique (map (node: node.system) (lib.attrValues nodes));

    # Output names are den's defaults for hosts (nixosConfigurations /
    # darwinConfigurations / systemConfigs).
    #
    # Homes are pinned to the NODE name instead of den's `user@host` default:
    # everything downstream (deploy nodes, Taskfile routes, hostEvalChecks)
    # keys homes by node name, and Phase 4 must not change any output name.
    # TODO(Phase 5): when the second (test) user lands, revisit this — two
    # users on one host would collide on the node name and need `user@host`
    # keys plus consumer updates.
    schema.home =
      {
        config,
        lib,
        ...
      }:
      {
        intoAttr = lib.mkDefault [
          "homeConfigurations"
          (lib.last (lib.splitString "@" config.name))
        ];
      };
  };
}
