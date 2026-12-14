{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.langs.pnpm;

  # pnpm 全局配置。用 pkgs.formats.yaml 生成，避免手写 YAML 文本。
  pnpmConfig = {
    # 只允许安装至少 7 天前发布的包，降低恶意新版本被立即安装的风险。
    minimumReleaseAge = 10080;
    # 禁止传递依赖通过 git / tarball URL 等非常规源拉取代码，收窄供应链来源。
    blockExoticSubdeps = true;
    # 包的新版本相较旧版本降低信任级别时拒绝安装。
    trustPolicy = "no-downgrade";
    # 对发布已久的老包不再强制执行 trustPolicy，减少缺少 provenance 的误伤。
    trustPolicyIgnoreAfter = 43200;
    # 依赖状态与锁文件不一致时直接报错，避免在脏 node_modules 下执行脚本。
    verifyDepsBeforeRun = "error";
  };
in
{
  # 默认开启，保持现有 host 行为；小配额 host 可显式关闭。
  options.modules.langs.pnpm = {
    enable = lib.mkEnableOption "pnpm/npm package manager configuration" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    programs.pnpm.enable = true;

    # programs.pnpm 只管理 package / PNPM_HOME / sessionPath，没有 config.yaml
    # 选项；配置文件仍由本模块生成。
    home.file = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      "Library/Preferences/pnpm/config.yaml".source =
        (pkgs.formats.yaml { }).generate "pnpm-config.yaml"
          pnpmConfig;
    };

    xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      "pnpm/config.yaml".source = (pkgs.formats.yaml { }).generate "pnpm-config.yaml" pnpmConfig;
    };

    # npm 侧对齐同样的冷却策略：没有 .npmrc 时 `npx` / `npm i` 会直接解析最新版。
    # 只在 npm >= 11.10 生效（min-release-age），低于该版本会忽略该键。
    programs.npm = {
      enable = true;
      package = null; # nodejs 在 ts.nix 的 home.packages 里，避免重复引入
      settings = {
        # 只解析至少 7 天前发布的版本（天）
        "min-release-age" = 7;
      };
    };
  };
}
