{
  config,
  lib,
  mylib,
}:
{
  deployRoutes = mylib.fleet.deployRoutes;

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
        lib.filterAttrs (name: _: (mylib.fleet.nodes.${name}.deploy or { }).auto or false) (
          config.flake.nixosConfigurations or { }
        )
      );
}
