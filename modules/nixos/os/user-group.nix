{
  config,
  globals,
  pkgs,
  userMeta,
  ...
}:
let
  inherit (userMeta) username;
in
{
  programs = {
    # 必须在modules里让bash生效（具体 bash/zsh 的自定义配置放到 hm 里）。
    # zsh 的 OS 层 enable 由 den.batteries.user-shell 提供。
    bash.enable = true;
  };

  # 用 userborn 替代 NixOS 默认的 update-users-groups.pl 激活脚本管理
  # passwd/group/shadow；mutableUsers = false 保留只读保护。
  services.userborn.enable = true;

  # ===== Shell 相关环境变量 =====
  # 可以在这里添加 shell 相关的全局环境变量
  # environment.variables = {
  #   SHELL = "${pkgs.zsh}/bin/zsh";
  # };

  users = {
    # Don't allow mutation of users outside the config.
    mutableUsers = false;

    # 设置系统默认用户 shell
    # 这会影响新创建的用户和通过 users.defaultUserShell 设置的用户
    defaultUserShell = pkgs.zsh;

    groups = {
      "${username}" = { };
      dialout = { };
      # for openocd (embedded system development)
      plugdev = { };
    };

    users = {
      # root's ssh key are mainly used for remote deployment
      root = {
        hashedPasswordFile = config.sops.secrets.ME_PASS_HASH.path;
        # 设置 root shell 为 zsh
        shell = pkgs.zsh;
        openssh.authorizedKeys.keys = globals.auth.adminKeys;
      };

      "${username}" = {
        # we have to use initialHashedPassword here when using tmpfs for /
        hashedPasswordFile = config.sops.secrets.ME_PASS_HASH.path;

        # !!! 需要添加该配置，否则无法使用 ssh luck@host 登录目标host
        openssh.authorizedKeys.keys = globals.auth.adminKeys;

        # home / isNormalUser / shell / wheel / networkmanager 由 den batteries
        # (define-user / primary-user / user-shell) 生成。
        extraGroups = [
          username
          "users"
          "nix-users" # allow nix-daemon access
          "input" # allow input event access (xremap etc.)
        ];
      };
    };
  };
}
