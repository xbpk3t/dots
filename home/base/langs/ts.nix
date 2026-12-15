{
  lib,
  pkgs,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.langs.ts;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # 分组开关：默认全开，保持其他 host 的现状；小配额 host（如 hm PA）按组裁剪。
  options.modules.langs.ts = {
    enable = lib.mkEnableOption "Node.js/TypeScript toolchain";

    # 分类1：额外运行时/执行器
    runtime.enable = lib.mkEnableOption "Extra JS/TS runtimes (tsx / bun)" // {
      default = true;
    };

    # 分类2：代码质量
    quality.enable =
      lib.mkEnableOption "JS/TS lint + format (eslint / oxlint / stylelint / prettier)"
      // {
        default = true;
      };

    # 分类3：依赖治理
    deps.enable = lib.mkEnableOption "npm dependency auditing (npm-check / npm-check-updates)" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      g.langs.ts.runtime
      ++ g.langs.ts.compiler
      ++ lib.optionals cfg.runtime.enable g.langs.ts.runtimeExtra
      ++ lib.optionals cfg.quality.enable (g.langs.ts.lint ++ g.langs.ts.format)
      ++ lib.optionals cfg.deps.enable g.langs.ts.deps;

    # $HOME/.config/.bunfig.toml
    # [2026-01-19] 安装 OMO 需要先安装bun
    programs.bun = lib.mkIf cfg.runtime.enable {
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
