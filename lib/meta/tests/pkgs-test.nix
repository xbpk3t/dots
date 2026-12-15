# nix-unit suite: facts/pkgs.nix ownership invariants.
#
# 1. every leaf is a non-empty list (纯数据：facts 里不允许出现聚合)
# 2. no package appears in two slices
#
# 派生视图的断言在 pkgs-views-test.nix，方向是 derived -> facts。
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
