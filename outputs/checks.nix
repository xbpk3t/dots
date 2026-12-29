{
  inputs,
  lib,
  mylib,
  pkgs,
  architectureOutput,
  deployChecks,
  missingOutputs,
}:
let
  libChecks = import ../tests {
    inherit pkgs;
    inherit (pkgs) lib;
  };

  nixUnitSuites = [
    (import ../lib/fleet/host-metadata-test.nix { inherit (mylib) fleet; })
    (import ../lib/kernel-tuning-test.nix { inherit (mylib) kernelTuning; })
    (import ../lib/hardware-profile-test.nix { inherit (mylib) hardwareProfile; })
    (import ../lib/meta/tests/desktop-power-profile-test.nix { inherit (mylib) desktopPowerProfile; })
    (import ../lib/meta/tests/tailscale-test.nix { inherit lib; })
    (import ../lib/mihomo/outbounds-test.nix { inherit lib; })
    (import ../lib/drift/inventory-test.nix { drift = import ../lib/drift { inherit lib; }; })
    (import ../lib/drift/detectors/package-absorption-test.nix { inherit lib; })
    (import ../lib/meta/tests/pkgs-test.nix {
      inherit pkgs lib;
      inherit (mylib) pkgsMeta;
    })
    (import ../lib/meta/tests/pkgs-views-test.nix {
      inherit pkgs lib;
      inherit (mylib) pkgsMeta pkgsViews;
    })
    (import ../lib/meta/tests/home-keys-test.nix {
      inherit pkgs lib;
      inherit (mylib) pkgsFacts homeKeysView;
    })
    (import ../tests/core-baseline-test.nix { inherit lib; })
  ];
  nixUnitTests = builtins.foldl' (acc: suite: acc // suite) { } nixUnitSuites;
  nixUnitTestCount = builtins.foldl' (
    total: suite: total + builtins.length (builtins.attrNames suite)
  ) 0 nixUnitSuites;

  hostEvalChecks =
    let
      arch = architectureOutput;
      allHosts = (arch.nixosConfigurations or { }) // (arch.darwinConfigurations or { });
      allSystems = arch.systemConfigs or { };
      allHomes = arch.homeConfigurations or { };
      evalOnlyScript = drvPath: builtins.seq drvPath ''echo "eval-ok" > $out'';
      mkEvalCheck = prefix: drvPath: pkgs.runCommandLocal "${prefix}" { } (evalOnlyScript drvPath);
      mkHostEval =
        name: cfg:
        lib.nameValuePair "host-eval-${name}" (
          mkEvalCheck "host-eval-${name}" cfg.config.system.build.toplevel.drvPath
        );
      mkSystemEval =
        name: cfg:
        lib.nameValuePair "host-eval-${name}" (
          mkEvalCheck "host-eval-${name}" cfg.config.build.toplevel.drvPath
        );
      mkHomeEval =
        name: cfg:
        lib.nameValuePair "hm-eval-${name}" (mkEvalCheck "hm-eval-${name}" cfg.activationPackage.drvPath);
    in
    (lib.mapAttrs' mkHostEval allHosts)
    // (lib.mapAttrs' mkSystemEval allSystems)
    // (lib.mapAttrs' mkHomeEval allHomes);
in
{
  checks =
    deployChecks
    // libChecks
    // hostEvalChecks
    // lib.optionalAttrs (missingOutputs != [ ]) {
      "output-names" = throw ''
        flake: den did not produce expected configuration outputs (or renamed them):
        ${lib.concatStringsSep "\n" missingOutputs}
      '';
    };

  nix-unit = {
    allowNetwork = true;
    inherit inputs;
    tests =
      assert lib.assertMsg (lib.all (name: lib.hasPrefix "test" name) (
        builtins.attrNames nixUnitTests
      )) "nix-unit: every test case name must start with 'test'";
      assert lib.assertMsg (
        builtins.length (builtins.attrNames nixUnitTests) == nixUnitTestCount
      ) "nix-unit: duplicate test case name across suites";
      nixUnitTests;
  };
}
