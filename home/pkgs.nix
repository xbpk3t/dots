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

  flattenHomeKeys =
    table:
    lib.concatMap (
      group:
      let
        v = table.${group};
      in
      if builtins.isList v then
        map (item: lib.splitString "." item) v
      else
        lib.concatMap (drawer: map (item: [ group ] ++ lib.splitString "." item) v.${drawer}) (
          lib.attrNames v
        )
    ) (lib.attrNames table);

  keyTree = lib.foldl' (acc: path: lib.recursiveUpdate acc (lib.setAttrByPath path { })) { } (
    flattenHomeKeys facts.homeKeys
  );

  all = lib.recursiveUpdate g keyTree;

  mkOptions =
    path: tree:
    {
      enable = lib.mkEnableOption "${lib.concatStringsSep "." path} packages";
    }
    // lib.optionalAttrs (builtins.isAttrs tree) (
      lib.mapAttrs (k: v: mkOptions (path ++ [ k ]) v) tree
    );

  # Root groups stay off unless enabled; descendants inherit from their parent.
  mkConfig =
    path: tree:
    lib.mapAttrs (
      k: v:
      let
        childPath = path ++ [ k ];
      in
      lib.optionalAttrs (path != [ ]) {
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
