{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.system.disk.clean;
  iniFormat = pkgs.formats.ini { };
in
{

  config.home = lib.mkIf cfg.enable {
    file.".config/bleachbit/bleachbit.ini" = {
      force = true;

      source = iniFormat.generate "bleachbit.ini" {
        bleachbit = {
          first_start = false;
          version = "6.0.0";
          check_online_updates = false;
          check_beta = false;
          shred = false;
          exit_done = false;
          delete_confirmation = true;
          debug = false;
        };

        "list/shred_drives" = {
          "0" = "${config.home.homeDirectory}/.cache";
        };

        # ——— preset 白名单（--preset 读取 [tree]）———
        # 仅用户态 tmp/cache/trash。
        # 刻意不写的高危项：
        #   system.memory      — swapoff/擦内存，VPS 易 OOM
        #   system.empty_space — 覆写空闲空间，极慢且不腾「已用」
        #   journald.clean     — 源码固定 --vacuum-size=1，过狠；用手写 journalctl --vacuum-*
        #   apt.*/dnf.*/pacman — NixOS 无对应路径；macOS 亦无关
        #   *.passwords / bash.history — 隐私/运维痕迹，按需手动
        tree = {
          "system.tmp" = true;
          "system.cache" = true;
          "system.trash" = true;
        };
      };
    };

    shellAliases = {
      "bbc" = "bleachbit -p --preset";
      "bbcc" = "bleachbit -c --preset";
      "bbl" = "bleachbit -l";
    };
  };
}
