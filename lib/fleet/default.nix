{ lib }:
let
  nodes = import ./nodes.nix { inherit lib; };
  common = import ./common.nix { inherit lib; };
  views = import ./views.nix { inherit lib; };
  deploy = import ./deploy.nix { inherit lib; };
  checks = import ./checks.nix { inherit lib; };
in
{
  inherit (nodes)
    nodes
    hasHome
    ;

  inherit (common)
    primaryHostForNode
    ;

  inherit (views)
    tailnetNodes
    derperNodes
    singboxServers
    ;

  inherit (deploy)
    deployRoutes
    deployableNodes
    mkDeployNode
    ;

  inherit checks;

  nezha = {
    hub = views.nezhaHub;
    server = views.nezhaServer;
    defaultPort = views.nezhaDefaultPort;
  };
}
