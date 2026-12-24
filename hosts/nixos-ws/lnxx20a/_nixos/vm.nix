{ lib, ... }:
{
  # qemu-vm 模块只在 VM 变体里加载，所以 VM 参数必须写在这里面。
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 8192;
      cores = 4;
      # MiB；default "auto" 会贴 closure 上限，没有余量给 /var 和 HM 激活。
      diskSize = 24576;
    };

    # VM 专用登录：跳过 sops 的密码 hash（文件不存在会让用户创建失败）。
    users.users.luck = {
      hashedPasswordFile = lib.mkForce null;
      password = "luck";
    };

    services.displayManager.autoLogin = {
      enable = true;
      user = "luck";
    };

    # 相应去掉「解密 secret 后才能建用户」的排序依赖。
    sops.secrets.ME_PASS_HASH.neededForUsers = lib.mkForce false;
  };
}
