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

    # $HOME/.config/.bunfig.toml
    # [2026-01-19] 安装 OMO 需要先安装bun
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
          # 新版本冷却 7 天（单位秒，bun >= 1.3）；与 pnpm/npm 的 7 天对齐
          minimumReleaseAge = 604800;
          lockfile = {
            # Whether to generate a non-Bun lockfile alongside bun.lock. (A bun.lock will always be created.) Currently "yarn" is the only supported value.
            print = "yarn";
          };
        };
      };
    };
  };
}
