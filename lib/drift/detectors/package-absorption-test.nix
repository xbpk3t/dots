{ lib }:
let
  detector = import ./package-absorption.nix;
  fake = marker: {
    passthru.absentFromNixpkgs = marker;
  };
  result = detector {
    inherit lib;
    candidates = {
      foo = fake "foo";
      bar = fake "bar";
      unmarked = { };
    };
    upstream = {
      foo = {
        type = "derivation";
      };
    };
  };
  nonDerivation = detector {
    inherit lib;
    candidates = {
      baz = fake "baz";
    };
    upstream = {
      baz = { };
    };
  };
in
{
  testLanded = {
    expr = result.landed;
    expected = [
      {
        package = "foo";
        marker = "foo";
      }
    ];
  };

  testOkFalseWhenLanded = {
    expr = result.ok;
    expected = false;
  };

  testUnmarkedIgnored = {
    expr = builtins.map (item: item.package) result.landed;
    expected = [ "foo" ];
  };

  testNonDerivationIgnored = {
    expr = nonDerivation.landed;
    expected = [ ];
  };
}
