{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.os.disk;
  g = mylib.pkgsMeta { inherit pkgs; };
  # 同 herdr.nix 的 tomlFormat：只绑定 format 渲染器，配置本体写在 generate 的 attrset 里。
  # BleachBit 读的是 INI（不是 TOML），故用 formats.ini，不能套 tomlFormat.generate。
  iniFormat = pkgs.formats.ini { };
in
{
  options.modules.os.disk.enable = lib.mkEnableOption "disk tools (smartmontools / nvme-cli)";

  options.modules.os.disk.bleachbit.enable =
    lib.mkEnableOption "bleachbit (CLI/GUI cleaner + config/aliases)";

  config.home = lib.mkIf cfg.enable {
    packages =
      g.os.disk.tools
      ++ lib.optionals cfg.bleachbit.enable g.os.disk.clean
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux g.os.disk.linux;

    # 配置路径: ~/.config/bleachbit/bleachbit.ini
    # 结构化 nix → INI（同 herdr.nix 的 pkgs.formats.toml 思路）。
    # 走 home.file（与 herdr/hunk/mole 一致），不走 xdg.configFile：
    #   - 本仓库 .config 下声明式文件的惯例是 home.file.".config/..."
    #   - 路径等价于 XDG_CONFIG_HOME/bleachbit；BleachBit Constant.options_dir 也落在这里
    # ⚠️  Nix 注释不会带入生成的 INI；运行时 bleachbit -l / -p --preset 核对。
    # 自定义 CleanerML 可放 ~/.config/bleachbit/cleaners/（personal_cleaners_dir），需要时再补。
    file.".config/bleachbit/bleachbit.ini" = lib.mkIf cfg.bleachbit.enable {
      # 下次 switch 盖回安全 preset，防 GUI 误勾 memory/empty_space
      force = true;

      source = iniFormat.generate "bleachbit.ini" {
        # ——— 通用 ———
        bleachbit = {
          # 避免首次启动冲掉我们写的 [tree] preset
          first_start = false;
          version = "6.0.0";
          # 检查更新会打外网；VPS/无 GUI 关掉
          check_online_updates = false;
          check_beta = false;
          # 删除前不默认 shred（-o）；需要时 CLI 显式 --overwrite
          shred = false;
          exit_done = false;
          delete_confirmation = true;
          debug = false;
        };

        # shred/wipe 空闲空间时的目标；仅显式 -w/-o 时相关。
        # 指向用户 cache，避免误对 / 或数据盘 wipe。
        # homeDirectory：不要 builtins.getEnv "HOME"（pure eval 常空，跨机构建会错）。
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

    # 对齐 mole.nix 的 moc/mop：永远先 preview，再显式 clean。
    # bbc  = preview preset（只看不删）
    # bbcc = clean preset（真删，受上方 [tree] 白名单约束）
    # bbl  = 列出全部 cleaner.option
    # 不要做「--all-but-warning」类 alias，避免误开 system.memory / empty_space。
    shellAliases = lib.mkIf cfg.bleachbit.enable {
      "bbc" = "bleachbit -p --preset";
      "bbcc" = "bleachbit -c --preset";
      "bbl" = "bleachbit -l";
    };
  };

}
