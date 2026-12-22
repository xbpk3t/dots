{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.nh;
in
{
  options.modules.os.nh.enable =
    lib.mkEnableOption "Nix helper tools (nix-index / comma / nh; adds nix-tools CLI + deadnix leaves)";

  config = lib.mkIf cfg.enable {
    # Additional Nix management tools
    # 把这些支持 HM 的 Nix 相关工具放在这里，以便 Darwin 和 NixOS 复用。
    modules = {
      os.nix-tools.cli.enable = lib.mkDefault true;
      os.nix-tools.deadnix.enable = lib.mkDefault true;
    };

    programs = {
      nix-index = {
        enable = true;
      };

      nix-index-database = {

        comma = {
          # what: 让 `comma` 也复用 nix-index-database 提供的 wrapper。
          # why: 既然当前已经引入预生成 database，就顺手把 ad-hoc command lookup 统一到同一条索引链路，
          #      避免后面排查 `nix-locate` 和 `comma` 行为时出现两套数据来源。
          enable = true;
        };
      };

      # Nix Helper (nh)
      # https://github.com/nix-community/nh
      # https://mynixos.com/home-manager/options/programs.nh
      nh = {
        enable = true;
        clean = {
          enable = true;
          # 必须用 list：字符串在 Darwin 会被当成单个参数传给 launchd，
          # 导致 `nh clean user '--keep-since 7d --keep 5'` 解析失败（exit 2）。
          extraArgs = [
            "--keep-since"
            "7d"
            "--keep"
            "5"
          ];
        };
        flake = "${config.home.homeDirectory}/Desktop/dots";
      };
    };
  };
}
