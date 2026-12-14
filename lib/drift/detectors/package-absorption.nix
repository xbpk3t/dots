# C 类：本地打包的包是否已被 nixpkgs 收编。
#
# 只认显式 marker（passthru.absentFromNixpkgs），不对所有本地包做推断。
# 返回数据而不是 throw：runner 负责报告/issue，CI 不再挂 checks。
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
