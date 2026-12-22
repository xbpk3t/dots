# Home-Manager 配置的最小可运行底盘。
#
# 为什么放在 `home/core/` 而不是 `home/base/`：
#   - `home/core/` 的语义是「每个 host 都必须有的最小基线」，
#     从 c41e3f9 拆出 core / base 后，所有 host 的 home-modules 都
#     包含 `home/core`，没有任何 host 会绕过它。
#     baseline 允许清单由 tests/core-baseline-test.nix 守卫；非基线工具/配置
#     放 `home/base/` 并提供 modules.*.enable opt-in。
#   - `home/base/` 的语义是「富配置（GUI / CLI 工具的可选项）」，
#     nixos-vps 的 server 角色显式 *不* import `home/base`，
#     因此任何 home-manager 必备的 option 都不能挂在 `home/base/` 里，
#     否则该 host 求值时会因为缺少 `home.username` / `home.homeDirectory`
#     / `home.stateVersion` 而直接 fail（在 home-manager assertions 阶段）。
#
# 它设置的几件事都属于「不设置就无法生成 generation」的硬性要求：
#   1. `home.homeDirectory` —— 由 `home.username` 派生；`mkForce` 是为了覆盖
#      home-manager 基于 `getEnv "HOME"` 的默认推断，在 cross-system /
#      pure eval 场景下后者可能为空或指向 builder 临时目录，必须显式钉死。
#      `home.username` 本身由 den.batteries.define-user 生成。
#   2. `home.stateVersion` —— state migration 锚点，`mkDefault` 允许 host
#      在升级时按需 override；默认取 host metadata 的 `stateVersion`
#   3. `programs.home-manager.enable` —— 让 home-manager 自管自身，否则
#      `home-manager switch` 这类 CLI 在用户 profile 里就拿不到
{
  config,
  pkgs,
  lib,
  stateVersion,
  ...
}:
{
  # 所有 host 的 HM 都 import 本文件：统一的 home.packages/facts 开关入口。
  imports = [ ../pkgs.nix ];

  home = {
    homeDirectory = lib.mkForce (
      if config.home.username == "root" then
        "/root"
      else if pkgs.stdenv.hostPlatform.isDarwin then
        "/Users/${config.home.username}"
      else
        "/home/${config.home.username}"
    );
    stateVersion = lib.mkDefault stateVersion;
  };

  programs.home-manager.enable = true;
}
