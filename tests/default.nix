{
  pkgs,
  lib ? pkgs.lib,
}:
let
  mkEvalCheck =
    name: testFile:
    let
      testResult = import testFile { inherit lib; };
    in
    assert testResult.assertion;
    pkgs.writeText "${name}.json" (builtins.toJSON testResult.testResults);
in
{
  ports = mkEvalCheck "ports-test" ./ports-test.nix;
}
