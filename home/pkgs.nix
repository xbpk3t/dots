{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  g = mylib.pkgsMeta { inherit pkgs; };
  homeKeys = import ../lib/meta/facts/home-keys.nix;
  all = lib.recursiveUpdate g homeKeys;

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
