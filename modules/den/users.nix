# den.users registry + user aspects.
#
# User-wide facts live in `den.users`; host membership still comes from meta.nix
# (modules/den/hosts.nix lists users on den.hosts.<sys>.<name>). Host HM content
# lives in `<node>/_homeManager` and reaches each host user through the node
# aspect plus den.batteries.host-aspects, which projects the host aspect's
# homeManager half onto users that opt in via `classes = [ "homeManager" ]`.
#
# Standalone homes (sm and kind="home") keep their node-aspect homeManager key
# in modules/den/aspects.nix.
{
  den,
  inputs,
  lib,
  ...
}:
let
  inherit (import ../../lib/fleet/nodes.nix { inherit lib; })
    hostNodes
    primaryUser
    sharedHomeFor
    ;

  # Same extra modules the legacy instantiate path injected per user.
  homeExtraModules = import ./_home-extras.nix { inherit inputs; };

  # nixos/darwin are the classes with a host config; systemManager has no
  # networking.hostName and no home-manager host options.
  isOsHost =
    host:
    host != null
    && host ? class
    && builtins.elem host.class [
      "nixos"
      "darwin"
    ];

  # Extra users declared in meta.nix (`users.<name>`), deduplicated fleet-wide.
  # - host-only: sm/home nodes use `users.primary` as a selector, not a member;
  # - drop `primary` (it is not a user name);
  # - drop the primary user: the aspect merge below is right-biased, and
  #   extraAspect would otherwise shadow primaryAspect.
  extraUsers = lib.unique (
    lib.filter (user: user != primaryUser) (
      lib.concatMap (node: lib.attrNames (lib.removeAttrs (node.users or { }) [ "primary" ])) (
        lib.attrValues hostNodes
      )
    )
  );

  # user-shell is host-user only: a standalone home (sm-vps-hk, hm-lightvela)
  # also resolves the user aspect, and must not inherit the OS login shell.
  zshShellForHostUsers =
    {
      host ? null,
      home ? null,
      ...
    }:
    lib.optionalAttrs (home == null && isOsHost host) {
      includes = [ (den.batteries.user-shell "zsh") ];
    };

  # Primary user: shared extras globally and the account/identity batteries
  # (home dir, primary groups, zsh). host-aspects forwards the host aspect's
  # homeManager content — <host>/_homeManager — into this user's HM evaluation.
  # The placeholder `test` user deliberately does NOT include it, so it keeps
  # its own home/<user>/default.nix.
  primaryAspect = {
    includes = [
      den.batteries.define-user
      den.batteries.primary-user
      zshShellForHostUsers
      den.batteries.host-aspects
    ];
    homeManager.imports = homeExtraModules;
  };

  # Additional users follow the shared `home/<user>/default.nix` convention.
  # No user-shell: the placeholder test user is deliberately bash-only.
  extraAspect =
    user:
    let
      sharedHome = sharedHomeFor user;
    in
    {
      includes = [ den.batteries.define-user ];
      homeManager.imports = lib.optional (builtins.pathExists sharedHome) sharedHome ++ homeExtraModules;
    };
in
{
  den = {
    # den's transition defaults (user-aspects + mutual-provider) are inert for
    # this fleet: host HM content is delivered via host-aspects, and users
    # produce no host-class content. Acknowledge the migration so the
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

    # Hostname plus the HM settings the legacy instantiate path applied per
    # host (reuse the host's pkgs, no .backup files on activation).
    #
    # Gated to nixos/darwin: system-manager has no networking.hostName and no
    # home-manager host options. `host.home-manager.enable` is den's own
    # "this host has an HM user" predicate; hosts without one do not import
    # the home-manager module, so setting home-manager.* there would be an
    # unknown option.
    schema.host.includes = [
      (
        { host, ... }:
        lib.optionalAttrs (isOsHost host) {
          includes = [ den.batteries.hostname ];
        }
      )
      (
        { host, ... }:
        lib.optionalAttrs (isOsHost host && host.home-manager.enable) {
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
