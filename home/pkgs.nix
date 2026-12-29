{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  facts = mylib.pkgsFacts { inherit pkgs; };
  g = facts.packages;
  view = mylib.homeKeysView {
    inherit (facts) homeKeys;
    packages = g;
  };

  pathKey = path: lib.concatStringsSep "." path;
  keySet = lib.listToAttrs (map (path: lib.nameValuePair (pathKey path) true) view.paths);
  isKey = path: keySet ? ${pathKey path};

  hasPackageNode =
    node: path:
    if path == [ ] then
      true
    else if builtins.isAttrs node && node ? ${builtins.head path} then
      hasPackageNode node.${builtins.head path} (builtins.tail path)
    else
      false;

  # 只有显式 homeKey 与 packages 树节点有 enable 开关；desktop/hm/darwin 这类
  # 纯命名空间节点不生成，避免看似可用的 umbrella 级联出必填参数或互斥断言。
  enableNode = path: isKey path || hasPackageNode g path;

  all = lib.recursiveUpdate g view.tree;

  mkOptions =
    path: tree:
    lib.optionalAttrs (enableNode path) {
      enable = lib.mkEnableOption (pathKey path);
    }
    // lib.optionalAttrs (builtins.isAttrs tree) (
      lib.mapAttrs (k: v: mkOptions (path ++ [ k ]) v) tree
    );

  # Root nodes stay off unless enabled; descendants inherit only through a parent
  # that itself has an enable switch.
  mkConfig =
    path: tree:
    lib.mapAttrs (
      k: v:
      let
        childPath = path ++ [ k ];
        parentHasEnable = path != [ ] && enableNode path;
      in
      lib.optionalAttrs (parentHasEnable && enableNode childPath) {
        enable = lib.mkIf (lib.getAttrFromPath (path ++ [ "enable" ]) config.modules) (lib.mkDefault true);
      }
      // lib.optionalAttrs (builtins.isAttrs v) (mkConfig childPath v)
    ) tree;

  packagesAt =
    path: tree:
    if builtins.isList tree then
      lib.optionals (lib.getAttrFromPath (path ++ [ "enable" ]) config.modules) tree
    else
      lib.concatMap (k: packagesAt (path ++ [ k ]) tree.${k}) (builtins.attrNames tree);

in
{
  options.modules = lib.mapAttrs (k: v: mkOptions [ k ] v) all;

  config = {
    modules = mkConfig [ ] all;
    home.packages = packagesAt [ ] all;
  };
}
