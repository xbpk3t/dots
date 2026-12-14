{
  lib,
  pkgs,
  ...
}:
let
  # pnpm 全局配置（YAML 文本）。
  #
  # programs.pnpm 只管理 package / PNPM_HOME / sessionPath，没有 config.yaml
  # 选项；因此配置文本内联在这里，由 home.file / xdg.configFile 写入。
  pnpmConfig = ''
    # pnpm >= 11 读这个文件（camelCase 键名）；pnpm <= 10 读的是 ~/.config/pnpm/rc（kebab-case）。
    # 两条路径不通用，落在旧路径上等于没配 —— 改动前先 `pnpm --version`，改完用
    # `pnpm config get minimum-release-age` 确认读到了。

    # 只允许安装至少 7 天前发布的包，降低恶意新版本被立即安装的风险
    minimumReleaseAge: 10080

    # 禁止传递依赖通过 git / tarball URL 等非常规源拉取代码，收窄供应链来源
    blockExoticSubdeps: true

    # 如果包的新版本相较旧版本降低了信任级别，则拒绝安装
    # 这可以拦住一部分「包被接管后重新发布」的场景
    trustPolicy: no-downgrade

    # 对发布已久的老包不再强制执行 trustPolicy，减少历史包缺少 provenance 带来的误伤
    trustPolicyIgnoreAfter: 43200

    # 在执行 pnpm run / pnpm exec 前，若依赖状态与锁文件不一致则直接报错
    # 避免在脏的 node_modules 状态下误执行脚本
    verifyDepsBeforeRun: error

    # 更激进的 build script 审批策略先不默认全局开启，否则容易把现有项目安装流程打断。
    # 如果后续你要进一步收紧，可以按项目逐步启用下面两项，并显式维护 allowBuilds。
    # strictDepBuilds: true
    # allowBuilds:
    #   esbuild: true
  '';
in
{
  # pnpm 是跨语言的包管理器；PNPM_HOME / sessionPath 由模块统一管理，
  # 不再在 home/core/os/session.nix 手写。
  programs.pnpm.enable = true;

  home.file = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    "Library/Preferences/pnpm/config.yaml".text = pnpmConfig;
  };

  xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    "pnpm/config.yaml".text = pnpmConfig;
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
}
