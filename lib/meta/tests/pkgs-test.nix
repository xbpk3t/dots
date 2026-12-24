{
  pkgs,
  lib,
  pkgsMeta,
}:
let
  g = pkgsMeta { inherit pkgs; };

  collect =
    prefix: value:
    if builtins.isList value then
      [
        {
          path = prefix;
          packages = value;
        }
      ]
    else if builtins.isAttrs value then
      lib.concatLists (lib.mapAttrsToList (k: v: collect (prefix ++ [ k ]) v) value)
    else
      throw "pkgsMeta: leaf ${lib.concatStringsSep "." prefix} is not a list";

  leaves = collect [ ] g;
  allPkgs = lib.concatMap (l: l.packages) leaves;
  names = map lib.getName allPkgs;
  countOf = x: l: builtins.length (builtins.filter (y: y == x) l);
  dups = lib.unique (builtins.filter (x: countOf x names > 1) names);
in
{
  testPkgsMetaLeavesAreLists = {
    expr = lib.all (l: lib.isList l.packages) leaves;
    expected = true;
  };

  testPkgsMetaNonEmpty = {
    expr = lib.all (l: l.packages != [ ]) leaves;
    expected = true;
  };

  testPkgsMetaDisjoint = {
    expr = dups;
    expected = [ ];
  };
}
