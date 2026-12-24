{
  config,
  inputs,
  lib,
  mylib,
  currentSystem,
}:
let
  deployableNodes = lib.filterAttrs (
    _: node: node.deployDriver == "deploy-rs"
  ) mylib.fleet.deployableNodes;

  deployNodes = lib.mapAttrs (
    name: node:
    mylib.fleet.mkDeployNode {
      inherit name node;
      deployLib = inputs."deploy-rs".lib.${node.system};
      nixosConfiguration = config.flake.nixosConfigurations.${name} or null;
      darwinConfiguration = config.flake.darwinConfigurations.${name} or null;
      systemConfiguration = config.flake.systemConfigs.${name} or null;
      homeConfiguration = config.flake.homeConfigurations.${name} or null;
    }
  ) deployableNodes;

  deployCurrent = {
    nodes = lib.filterAttrs (
      name: _: (mylib.fleet.nodes.${name}.system or null) == currentSystem
    ) deployNodes;
  };

  deployChecksFor =
    system:
    if
      currentSystem != null
      && system == currentSystem
      && builtins.hasAttr currentSystem inputs."deploy-rs".lib
    then
      inputs."deploy-rs".lib.${currentSystem}.deployChecks deployCurrent
    else
      { };
in
{
  inherit deployChecksFor;

  deployRoutes = mylib.fleet.deployRoutes;

  deploy = {
    nodes = deployNodes;
  };

  hydraJobs =
    lib.mapAttrs'
      (
        name: cfg:
        let
          system = cfg.config.nixpkgs.hostPlatform.system;
        in
        lib.nameValuePair "${system}.${name}" cfg.config.system.build.toplevel
      )
      (
        lib.filterAttrs (name: _: (mylib.fleet.nodes.${name}.deploy or { }).hydraJob or false) (
          config.flake.nixosConfigurations or { }
        )
      );
}
