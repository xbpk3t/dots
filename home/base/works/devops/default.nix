{
  pkgs,
  mylib,
  config,
  lib,
  ...
}:
let
  cfg = config.modules.devops.basePackages;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.basePackages.enable =
    lib.mkEnableOption "devops base packages (link quality + media tools)";

  config = lib.mkIf cfg.enable {
    home.packages =
      g.works.cicd.code-quality.tools
      ++ g.os.shell-tools.urls
      ++ g.os.images-cli.tools
      ++ g.os.diagram.graph;

    home.sessionVariables = {
      TAILSCALE_API_KEY = "$(cat ${config.sops.secrets.TAILSCALE_API_KEY.path})";
    };
  };

}
