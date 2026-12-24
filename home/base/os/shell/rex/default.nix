{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.rex;
in
{
  imports = [ inputs.rex.homeManagerModules.default ];

  options.modules.os.rex = {
    enable = lib.mkEnableOption "rex (terminal multiplexer; Linux 只有 server)";

    server = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        是否在本机跑 personal rex server。Linux 默认开；darwin 必须 false
        （app 自带 server，services.rex 在 darwin 上会让构建失败）。
      '';
    };

    installCli = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        是否由 nix 安装 rex 二进制（同时带 terminfo 与 ssh guard）。
        用 rex-app 的机器设 false：官方建议 package = null，否则两套 rex
        会抢同一个 socket。此时 terminfo/sshGuard 默认关闭，需要时跑一次
        `rex terminfo setup`。
      '';
    };

    configFile = lib.mkOption {
      type = lib.types.path;
      default = ./init.lua;
      description = ''
        programs.rex.config 的来源，内容会被写到 ~/.config/rex/init.lua。

        ⚠ 这是 path，求值时会被拷进 store：部署后 ~/.config/rex/init.lua 指向
        store 里的只读快照。改仓库文件后需要重新 `home-manager switch` 才生效，
        `rex config reload` 读到的是旧快照。若要「改完 reload 即生效」，改成
        mkOutOfStoreSymlink 指回工作树（受上游 option 类型限制时，至少不要
        期待 reload 生效）。
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    programs.rex = {
      enable = true;
      config = cfg.configFile;
    }
    // lib.optionalAttrs (!cfg.installCli) { package = null; };

    services.rex.enable = cfg.server && pkgs.stdenv.hostPlatform.isLinux;

    assertions = [
      {
        assertion = !(cfg.server && !cfg.installCli && pkgs.stdenv.hostPlatform.isLinux);
        message = "modules.os.rex: Linux 上 server=true 时 installCli 也必须为 true（否则 service 会跑 flake 自带 rex，与 app 二进制抢 socket）";
      }
    ];
  };
}
