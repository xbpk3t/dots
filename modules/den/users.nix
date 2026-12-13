# den.users registry + user aspects.
#
# User-wide facts live in `den.users`; host membership still comes from meta.nix
# (modules/den/hosts.nix lists users on den.hosts.<sys>.<name>). Per-host Home
# Manager content is attached with `provides.<host>.homeManager`, which den's
# home-env battery forwards to `home-manager.users.<user>`.
#
# Why per-host provides instead of a host-aspect homeManager key: den's
# home-env resolves the USER aspect at the host context; a homeManager key on
# the host aspect is not part of that resolution. Standalone homes (sm and
# kind="home") keep their node-aspect homeManager key in modules/den/aspects.nix.
{
  den,
  inputs,
  lib,
  ...
}:
let
  inherit (import ../../lib/fleet/nodes.nix { inherit lib; }) nodes;

  primaryUser = (import ../../lib/globals.nix).identity.user.username;

  # Same extra modules the legacy instantiate path injected per user.
  homeExtraModules = [
    inputs.nix-index-database.homeModules.default
    inputs.sops-nix.homeManagerModules.sops
  ];

  # Extra users declared in meta.nix (`users.<name>`), deduplicated fleet-wide.
  extraUsers = lib.unique (
    lib.concatMap (node: lib.attrNames (node.users or { })) (lib.attrValues nodes)
  );

  # OS hosts that carry a per-host home.nix. sm/home-only nodes are excluded:
  # their home content stays on the standalone home aspect.
  hostHomes = lib.filterAttrs (
    _: node: node.kind != "sm" && node.kind != "home" && builtins.pathExists (node.path + "/home.nix")
  ) nodes;

  # user-shell is host-user only: a standalone home (sm-vps-hk, hm-lightvela)
  # also resolves the user aspect, and must not inherit the OS login shell.
  zshShellForHostUsers =
    {
      host,
      home ? null,
      ...
    }:
    lib.optionalAttrs
      (
        home == null
        && host ? class
        && builtins.elem host.class [
          "nixos"
          "darwin"
        ]
      )
      {
        includes = [ (den.batteries.user-shell "zsh") ];
      };

  # Primary user: shared extras globally, per-host home.nix via provides,
  # and the account/identity batteries (home dir, primary groups, zsh).
  primaryAspect = {
    includes = [
      den.batteries.define-user
      den.batteries.primary-user
      zshShellForHostUsers
    ];
    homeManager.imports = homeExtraModules;
    provides = lib.mapAttrs' (
      name: _: lib.nameValuePair name { homeManager.imports = [ (nodes.${name}.path + "/home.nix") ]; }
    ) hostHomes;
  };

  # Additional users follow the shared `home/<user>/default.nix` convention.
  # No user-shell: the placeholder test user is deliberately bash-only.
  extraAspect =
    user:
    let
      sharedHome = ../../home + "/${user}/default.nix";
    in
    {
      includes = [ den.batteries.define-user ];
      homeManager.imports = lib.optional (builtins.pathExists sharedHome) sharedHome ++ homeExtraModules;
    };
in
{
  den = {
    # den's transition defaults (user-aspects + mutual-provider) are inert for
    # this fleet: host HM content is delivered via user-aspect provides, and
    # users produce no host-class content. Acknowledge the migration so the
    # 2027-01-01 removal cannot change behavior (verified drv-identical).
    migrations.user-host-content.acknowledged = true;

    # User-wide defaults. Hosts without home content force the class off in
    # modules/den/hosts.nix, so this cannot register an empty home.
    users = lib.genAttrs ([ primaryUser ] ++ extraUsers) (_: {
      classes = [ "homeManager" ];
    });

    aspects = {
      ${primaryUser} = primaryAspect;
    }
    // lib.genAttrs extraUsers extraAspect;

    # HM settings the legacy instantiate path applied per host: reuse the
    # host's pkgs and do not create .backup files on activation.
    #
    # This is an include, not a schema declaration: `host` is bound at the
    # entity scope, so reading host.class / host.users here is allowed (a
    # den.schema.host declaration would be folded before `host` exists).
    # Gated on the same condition den's home-env uses (a user with the class):
    # hosts without any HM user do not import the home-manager module, so
    # setting home-manager.* there would be an unknown option.
    schema.host.includes = [
      # Hostname comes from the host entity (hostMeta.hostName, derived by
      # lib/fleet/nodes.nix). Gated to nixos/darwin: system-manager has no
      # networking.hostName option, so the battery must not fire on sm hosts.
      (
        { host, ... }:
        lib.optionalAttrs
          (
            host ? class
            && builtins.elem host.class [
              "nixos"
              "darwin"
            ]
          )
          {
            includes = [ den.batteries.hostname ];
          }
      )
      (
        { host, ... }:
        let
          hasHmUser = lib.any (user: lib.elem "homeManager" (user.classes or [ ])) (
            lib.attrValues (host.users or { })
          );
        in
        lib.optionalAttrs
          (
            host ? class
            && builtins.elem host.class [
              "nixos"
              "darwin"
            ]
            && hasHmUser
          )
          {
            ${host.class}.home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = null;
            };
          }
      )
    ];
  };
}
