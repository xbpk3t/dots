{
  lib,
  candidates,
  upstream,
}:
let
  markerOf =
    package:
    let
      evaluated = builtins.tryEval (
        package.passthru.absentFromNixpkgs or package.absentFromNixpkgs or null
      );
    in
    evaluated.value or null;

  landed = lib.concatLists (
    lib.mapAttrsToList (
      name: package:
      let
        marker = markerOf package;
      in
      lib.optional (marker != null && upstream ? ${marker} && lib.isDerivation upstream.${marker}) {
        package = name;
        inherit marker;
      }
    ) candidates
  );
in
{
  inherit landed;
  ok = landed == [ ];
}
