{ lib }:
let
  inherit (import ./common.nix { inherit lib; })
    allNodes
    primaryHostForNode
    lifecycleOf
    isRetired
    defaultDeploySshUser
    ;

  deployableNodes = lib.filterAttrs (
    _: node: (node.deployDriver != null || (node.deploy or { }).auto or false) && !(isRetired node)
  ) allNodes;

  sshOptsFor =
    node: defaultSshPort:
    let
      ssh = node.ssh or { };
      sshPort = ssh.port or defaultSshPort;
    in
    (ssh.opts or [ ])
    ++ lib.optionals (sshPort != null) [
      "-p"
      (toString sshPort)
    ];

  deployRoutes = lib.mapAttrs (name: node: {
    driver = node.deployDriver;
    inherit (node) kind;
    host = node.ssh.host or (primaryHostForNode name node);
    sshUser = node.ssh.user or (defaultDeploySshUser node);
    port = node.ssh.port or null;
    sshOpts = sshOptsFor node null;
    auto = (node.deploy or { }).auto or false;
    lifecycle = lifecycleOf node;
    inherit (node) system;
  }) deployableNodes;
in
{
  inherit deployRoutes;
}
