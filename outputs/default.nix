{
  config,
  inputs,
  lib,
  ...
}:
let
  supportedSystems = [
    "aarch64-darwin"
    "x86_64-linux"
  ];

  mylib = import ../lib { inherit lib; };

  globals = import ../lib/meta/facts/globals.nix;

  specialArgsLib = import ../lib/special-args.nix { inherit inputs globals; };
  inherit (specialArgsLib)
    genSpecialArgs
    ;

  nodesBySystem = lib.groupBy (node: node.system) (builtins.attrValues mylib.fleet.nodes);

  namesOfKind =
    system: kind: map (n: n.name) (lib.filter (n: n.kind == kind) (nodesBySystem.${system} or [ ]));

  architectureOutputs = lib.genAttrs supportedSystems (
    system:
    let
      pick = kind: attrs: lib.filterAttrs (name: _: builtins.elem name (namesOfKind system kind)) attrs;
    in
    {
      nixosConfigurations = pick "nixos" (config.flake.nixosConfigurations or { });
      darwinConfigurations = pick "darwin" (config.flake.darwinConfigurations or { });
      systemConfigs = pick "sm" (config.flake.systemConfigs or { });
      homeConfigurations =
        pick "sm" (config.flake.homeConfigurations or { })
        // pick "home" (config.flake.homeConfigurations or { });
    }
  );

  unsupportedNodes = lib.filter (node: !(builtins.elem node.system supportedSystems)) (
    builtins.attrValues mylib.fleet.nodes
  );

  missingSystemHosts = lib.filter (system: !(builtins.hasAttr system nodesBySystem)) supportedSystems;

  smHomeNames =
    system:
    map (n: n.name) (
      lib.filter (n: n.kind == "sm" && mylib.fleet.hasHome n) (nodesBySystem.${system} or [ ])
    );
  missingOutputsFor =
    system:
    let
      check =
        label: expected: attrs:
        let
          missing = lib.filter (n: !(builtins.hasAttr n attrs)) expected;
        in
        lib.optional (missing != [ ]) "${system}/${label}: ${lib.concatStringsSep "," missing}";
      out = architectureOutputs.${system};
    in
    lib.flatten [
      (check "nixosConfigurations" (namesOfKind system "nixos") out.nixosConfigurations)
      (check "darwinConfigurations" (namesOfKind system "darwin") out.darwinConfigurations)
      (check "systemConfigs" (namesOfKind system "sm") out.systemConfigs)
      (check "homeConfigurations" (
        smHomeNames system ++ namesOfKind system "home"
      ) out.homeConfigurations)
    ];
  currentSystem = builtins.currentSystem or null;

  deployOutputs = import ./deploy.nix {
    inherit
      config
      inputs
      lib
      mylib
      currentSystem
      ;
  };

  factOutputs = import ./facts.nix {
    inherit config lib mylib;
  };
in
assert lib.assertMsg (unsupportedNodes == [ ])
  "fleet: nodes declare unsupported systems: ${
    lib.concatMapStringsSep ", " (n: n.name) unsupportedNodes
  }";
assert lib.assertMsg (
  missingSystemHosts == [ ]
) "flake: supported systems have no host outputs: ${lib.concatStringsSep ", " missingSystemHosts}";
{
  systems = supportedSystems;

  perSystem =
    { system, ... }:
    let
      specialArgs = genSpecialArgs system mylib;
      inherit (specialArgs) pkgs;
      architectureOutput = architectureOutputs.${system};
      checks = import ./checks.nix {
        inherit
          inputs
          lib
          mylib
          pkgs
          architectureOutput
          ;
        deployChecks = deployOutputs.deployChecksFor system;
        missingOutputs = missingOutputsFor system;
      };
      ciTools = mylib.ciTools { inherit pkgs; };
    in
    {
      apps = {
        deploy-rs = inputs."deploy-rs".apps.${system}.deploy-rs;
        default = inputs."deploy-rs".apps.${system}.default;
      }
      //
        lib.optionalAttrs
          (
            pkgs.stdenv.hostPlatform.isLinux
            && builtins.hasAttr "packages" inputs.nixos-facter
            && builtins.hasAttr system inputs.nixos-facter.packages
            && builtins.hasAttr "default" inputs.nixos-facter.packages.${system}
          )
          {
            nixos-facter = {
              type = "app";
              program = "${inputs.nixos-facter.packages.${system}.default}/bin/nixos-facter";
            };
          };

      packages = lib.optionalAttrs (system == "aarch64-darwin") {
        android-rebuild = inputs.nix-android.packages.${system}.android-rebuild;
      };

      inherit (checks) checks;
      inherit (checks) nix-unit;

      devShells = {
        default = pkgs.mkShell {
          name = "dots-dev";
          packages = mylib.precommitTools { inherit pkgs; };
        };

        infra = pkgs.mkShell {
          name = "dots-infra";
          packages = lib.concatLists (lib.attrValues (mylib.infraTools { inherit pkgs; }));
          shellHook = ''
            export NIX_PATH="nixpkgs=${pkgs.path}"
          '';
        };

        ci-task = pkgs.mkShellNoCC {
          name = "dots-ci-task";
          packages = ciTools.task;
        };

        ci-pc = pkgs.mkShellNoCC {
          name = "dots-ci-pc";
          packages = ciTools.pc ++ [ pkgs.nushell ];
        };

        ci-size = pkgs.mkShellNoCC {
          name = "dots-ci-size";
          packages = ciTools.task ++ [ pkgs.nushell ];
        };

        ci-infra = pkgs.mkShellNoCC {
          name = "dots-ci-infra";
          packages = ciTools.infra;
        };

        ci-check = pkgs.mkShellNoCC {
          name = "dots-ci-check";
          packages = ciTools.check;
        };
      };
    };

  flake = {
    inherit (factOutputs) infraFacts;

    androidConfigurations.phone = inputs.nix-android.lib.mkDevice {
      system = "aarch64-darwin";
      modules = [ (mylib.relativeToRoot "taskfile/nix/nix-android/phone.nix") ];
      lockFile = mylib.relativeToRoot "taskfile/nix/nix-android/apps.lock.json";
    };

    inherit (deployOutputs) deployRoutes;
    inherit (deployOutputs) deploy;
    inherit (deployOutputs) hydraJobs;

    inherit (factOutputs) fleetFacts;

    inherit (factOutputs) fleetMetadata;
  };
}
