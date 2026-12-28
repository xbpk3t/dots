{
  lib,
  config,
  ...
}:
let
  cfg = config.modules.darwin.environment;
in
{
  options.modules.darwin.environment.enable = lib.mkEnableOption "Darwin system-wide environment";

  config = lib.mkIf cfg.enable {
    # 系统 nix-darwin 默认注入 `EDITOR=nano`（interactive shell 里
    # home-manager 设的却是 hx = 另一源）。两个来源不一致。
    # 处理：强统一到 hx，使 GUI app / daemon / sudo 环境不再回落 nano。
    environment.variables = {
      EDITOR = lib.mkForce "hx";
      VISUAL = lib.mkForce "hx";
    };

    # modules/nixos/os/base/openssh.nix 显式 `environment.enableAllTerminfo = true`
    # 来保证远端/SSH 终端的 terminfo 完整（如 ghostty ssh 连入不退化 vt100）。
    # darwin 侧此前缺这条基线 —— 这里补齐对齐。nix-darwin 默认 false。
    environment.enableAllTerminfo = true;
  };
}
