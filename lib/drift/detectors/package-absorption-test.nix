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
      foo = { };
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
    expr = builtins.length result.landed;
    expected = 1;
  };
}
