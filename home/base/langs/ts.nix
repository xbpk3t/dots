{
  lib,
  config,
  ...
}:
let
  cfg = config.modules.langs.ts.runtimeExtra;
in
{
  config = lib.mkIf cfg.enable {

    programs.bun = {
      enable = true;
      enableGitIntegration = true;
      settings = {
        smol = true;
        telemetry = false;
        test = {
          coverage = true;
          coverageThreshold = 0.9;
        };
        install = {
          minimumReleaseAge = 604800;
          lockfile = {
            print = "yarn";
          };
        };
      };
    };
  };
}
