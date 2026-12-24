{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.langs.pnpm;

  pnpmConfig = {
    minimumReleaseAge = 10080;
    blockExoticSubdeps = true;
    trustPolicy = "no-downgrade";
    trustPolicyIgnoreAfter = 43200;
    verifyDepsBeforeRun = "error";
  };

  pnpmConfigFile = (pkgs.formats.yaml { }).generate "pnpm-config.yaml" pnpmConfig;
in
{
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
      "Library/Preferences/pnpm/config.yaml".source = pnpmConfigFile;
    };

    xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      "pnpm/config.yaml".source = pnpmConfigFile;
    };

    # npm 侧对齐同样的冷却策略：没有 .npmrc 时 `npx` / `npm i` 会直接解析最新版。
    # 只在 npm >= 11.10 生效（min-release-age），低于该版本会忽略该键。
    programs.npm = {
      enable = true;
      package = null;
      settings = {
        "min-release-age" = 7;
      };
    };
  };
}
