# nix-unit suite: deriv/pkgs-views.nix 只引用 facts/pkgs.nix 里登记的包。
#
# 断言方向是 derived -> facts：view 里出现 facts 没有的包，说明有人绕过了
# inventory 直接加包，归属就不再单一。facts 侧的完整性与互斥性见 pkgs-test.nix。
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
