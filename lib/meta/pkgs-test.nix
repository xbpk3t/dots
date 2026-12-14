# nix-unit suite: pkgsMeta ownership invariants.
#
# 1. every leaf is a non-empty list
# 2. no package appears in two slices
# 3. the pre-commit view only references packages in the inventory
{
  pkgs,
  lib,
  pkgsMeta,
}:
let
  g = pkgsMeta { inherit pkgs; };
  slices = builtins.removeAttrs g [ "views" ];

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

  leaves = collect [ ] slices;
  allPkgs = lib.concatMap (l: l.packages) leaves;
  names = map lib.getName allPkgs;
  countOf = x: l: builtins.length (builtins.filter (y: y == x) l);
  dups = lib.unique (builtins.filter (x: countOf x names > 1) names);

  precommit = g.views.precommit;
  missingFromCatalog = builtins.filter (p: !(builtins.elem (lib.getName p) names)) precommit;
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

  testPrecommitToolsFromCatalog = {
    expr = map lib.getName missingFromCatalog;
    expected = [ ];
  };
}
