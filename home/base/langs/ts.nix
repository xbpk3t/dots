{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.modules.langs.ts;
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

    # 分类4：YAML 语言服务
    yaml.enable = lib.mkEnableOption "yaml-language-server" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      with pkgs;
      [
        # 分类1：Node.js/TypeScript 核心工具链
        # tags(desc): 核心工具链 > JavaScript运行时 > Node生态
        nodejs

        # tags(desc): 核心工具链 > 语言编译器 > TypeScript
        typescript
      ]
      ++ lib.optionals cfg.runtime.enable [
        # [2026-01-21] rebuild error, hash mismatch, so comment it
        # tags(desc): 执行器 > TypeScript运行 > Node生态
        tsx
        # error: 'ts-node' was removed because it is unmaintained, and since NodeJS 22.6.0+, experimental TypeScript support is built-in to NodeJS.
        # ts-node
      ]
      ++ lib.optionals cfg.quality.enable [
        # tags(desc): 代码质量 > CSS规范 > 前端
        stylelint

        # tags(desc): 代码质量 > 语法检查 > JavaScript/TypeScript
        eslint
        oxlint
        # tags(desc): 代码质量 > 格式化 > JavaScript/TypeScript
        prettier
      ]
      ++ lib.optionals cfg.deps.enable [
        # tags(desc): 依赖治理 > 版本审计 > npm生态
        npm-check
        # tags(desc): 依赖治理 > 版本升级 > npm生态
        npm-check-updates
      ]
      ++ lib.optionals cfg.yaml.enable [
        # tags(desc): 语言服务 > YAML > LSP
        yaml-language-server
      ];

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
