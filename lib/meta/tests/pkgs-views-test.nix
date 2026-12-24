{
  pkgs,
  lib,
  pkgsMeta,
  pkgsViews,
}:
let
  namesOf =
    tree:
    if builtins.isList tree then
      map lib.getName tree
    else if builtins.isAttrs tree then
      lib.concatMap namesOf (lib.attrValues tree)
    else
      throw "pkgsViews: leaf is not a list";

  catalog = namesOf (pkgsMeta {
    inherit pkgs;
  });
  views = pkgsViews { inherit pkgs; };
  missing = builtins.filter (n: !(builtins.elem n catalog)) (namesOf views);
in
{
  testPkgsViewsOnlyFromCatalog = {
    expr = lib.unique missing;
    expected = [ ];
  };
}
