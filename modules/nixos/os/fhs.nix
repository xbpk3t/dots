{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.fhs;
in
{
  options.modules.os.fhs.enable = lib.mkEnableOption "FHS environment (appimage/flatpak support)";

  config.environment.systemPackages = lib.optionals cfg.enable [
    (
      let
        base = pkgs.appimageTools.defaultFhsEnvArgs;
      in
      pkgs.buildFHSEnv (
        base
        // {
          name = "fhs";
          targetPkgs = pkgs: (base.targetPkgs pkgs) ++ [ pkgs.pkg-config ];
          profile = "export FHS=1";
          runScript = "zsh";
          extraOutputsToInstall = [ "dev" ];
        }
      )
    )
  ];
}
