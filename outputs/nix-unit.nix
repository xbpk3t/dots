{
  config,
  lib,
  flake-parts-lib,
  self,
  ...
}:
let
  overrideArg =
    name: value: "--override-input ${lib.escapeShellArg name} ${lib.escapeShellArg "${value}"}";
in
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    { lib, ... }:
    {
      options.nix-unit = {
        allowNetwork = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Allow network access in nix-unit checks via fixed-output derivation.";
        };

        inputs = lib.mkOption {
          type = lib.types.attrs;
          default = { };
          description = "Flake inputs overridden into the nix-unit invocation.";
        };

        tests = lib.mkOption {
          type = lib.types.attrs;
          default = { };
          description = "nix-unit test suite exposed as flake.tests.systems.<system>.";
        };
      };
    }
  );

  config = {
    flake.tests.systems = lib.mapAttrs (_: systemConfig: systemConfig.nix-unit.tests) config.allSystems;

    perSystem =
      {
        config,
        lib,
        pkgs,
        system,
        ...
      }:
      let
        rawCheck =
          pkgs.runCommand "nix-unit-check"
            {
              nativeBuildInputs = [ pkgs.nix-unit ];
              key = "";
            }
            ''
              export HOME="$(realpath .)"
              unset NIX_STORE
              export NIX_STORE_DIR=${builtins.storeDir}
              export NIX_REMOTE="$HOME/storedata"
              echo out=$out
              echo "Running tests for " ${lib.escapeShellArg system}
              nix-unit \
                --show-trace \
                --extra-experimental-features "flakes pipe-operators" \
                --accept-flake-config \
                ${lib.concatStringsSep " " (lib.mapAttrsToList overrideArg config.nix-unit.inputs)} \
                --flake ${self}#tests.systems.${system} \
                ;
              echo "Writing \"$key\" to $out"
              echo -n "$key" > $out
            '';

        key = "check derived from ${baseNameOf (builtins.unsafeDiscardStringContext rawCheck.drvPath)} is ok\n";

        networkedCheck = rawCheck.overrideAttrs (old: {
          inherit key;
          buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.cacert ];
          outputHashAlgo = "sha256";
          outputHashMode = "flat";
          outputHash = builtins.hashString "sha256" key;
        });
      in
      {
        checks.nix-unit = if config.nix-unit.allowNetwork then networkedCheck else rawCheck;
      };
  };
}
