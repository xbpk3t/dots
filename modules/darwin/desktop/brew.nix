{
  inputs,
  userMeta,
  lib,
  config,
  ...
}:
let
  inherit (userMeta) username;
  cfg = config.modules.darwin.brew;
in
{
  options.modules.darwin.brew.enable = lib.mkEnableOption "Homebrew (nix-homebrew)";

  imports = [
    inputs.nix-homebrew.darwinModules.nix-homebrew
  ];

  config = lib.mkIf cfg.enable {
    nix-homebrew = {
      enable = true;
      # Apple Silicon 常需 Rosetta 装 x86 cask
      # enableRosetta = pkgs.stdenv.hostPlatform.isAarch64;
      enableRosetta = false;
      user = username;
      autoMigrate = true;
    };

    homebrew = {
      enable = true;

      taps = [
      ];

      brews = [
        "vjeantet/tap/alerter"

      ];
      casks = [
        "alfred"
        "hammerspoon"

        "zed"

        "wechat"

        "google-chrome"

        # herdr-app：改由 llm-agents 的包提供（hosts/macos-ws/mba/_homeManager/home.nix 的
        # modules.devops.herdr-app.enable），配置走 files/herdr-app 的软链。
        # 两套并存会抢同一个 app 入口，所以 cask 注释掉。
        # herdr-app：桌面 app；本地 core 由 app 首次启动时自行安装（签名 bundle，
        # 保持 macOS Full Disk Access 授权稳定），不走 nix。
        # NOTE: [2026-11-15] 也可以直接走 llm-agents 的 herdr-app，之后再看。如果之后 linux desktop上要用 herdr-app，就走 llm-agents

        # rex-app：Superlogical 的终端 app，它自带 server（所以 mba 上
        # modules.devops.rex.server = false）。CLI 也不由 nix 装
        # （installCli = false），避免两套 rex 抢同一个 socket。
        "rex-app"

        "macshot"
      ];
      greedyCasks = true;

      onActivation = {
        # 只安装nix配置的pkg，除此之外全部移除
        cleanup = "zap";
        autoUpdate = false;
        upgrade = false;
      };

      # [2026-08-27] 不要用 brew 的 goPackages 来声明式管理，否则brew会自动安装 golang pkg（可能会跟nixpkgs的 golang version 冲突，导致很多问题）。另外 [programs.go.packages - MyNixOS](https://mynixos.com/home-manager/option/programs.go.packages) 也不是用来声明式管理 golang pkgs的。仅作记录。
      #
      # goPackages = [
      #   # https://github.com/cage1016/ak
      #   # 说明：goPackages 里不要带 `@latest`。nix-homebrew 会自动在 go install 后拼
      #   # 一个版本后缀，若这里写 `@latest` 会拼成 `ak@latest@latest` 导致
      #   # `unknown revision latest@latest` 安装失败（实测报错）。
      #   "github.com/cage1016/ak"

      #   "go.uber.org/mock/mockgen"

      #   # https://github.com/ChimeraCoder/gojson
      #   # "github.com/ChimeraCoder/gojson/gojson"
      # ];

    };
  };
}
