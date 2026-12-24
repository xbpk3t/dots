{ lib }:
let
  inherit (import ./nodes.nix { inherit lib; })
    allNodes
    primaryUser
    ;

  primaryHostForNode = name: node: node.tailscale.ip or node.ssh.host or name;

  hostingOf =
    node:
    let
      h = node.comments.hosting or null;
    in
    if h == null then { } else h;

  lifecycleOf = node: node.comments.lifecycle or "active";

  isRetired = node: lifecycleOf node == "retired";

  defaultDeploySshUser =
    node: if node.kind == "darwin" || node.kind == "sm" then primaryUser else "root";

  nodeList = lib.attrValues allNodes;
  every = pred: lib.all pred nodeList;
in
{
  inherit
    allNodes
    nodeList
    every
    primaryUser
    primaryHostForNode
    hostingOf
    lifecycleOf
    isRetired
    defaultDeploySshUser
    ;
}
