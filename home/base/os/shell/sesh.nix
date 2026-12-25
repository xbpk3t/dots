{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.sesh;
in
{
  # host:
  #   modules.os.sesh.enable = true;
  #
  # sesh 是终端会话管理器（tmux/herdr/herdr-app/Rex），和 rex/herdr-core 同属
  # os/shell 的 mux 工具层；这里固定走 Rex，由 home-manager programs.sesh 安装
  # 二进制并生成 ~/.config/sesh/sesh.toml。
  # 试用阶段先只作为可选模块，不放进 home/pkgs.nix facts。
  # 二进制来自本地 pkgs/sesh（覆盖 nixpkgs 2.34.0，原因见该包 NOTE）。
  options.modules.os.sesh = with lib; {
    enable = mkEnableOption "sesh terminal session manager (Rex multiplexer)";
  };

  config = lib.mkIf cfg.enable {
    programs.sesh = {
      enable = true;
      package = pkgs.sesh;
      # 不走 tmux，也不注入通用 `s` alias（避免和 shell 习惯/其他 alias 冲突）。
      enableAlias = false;
      enableTmuxIntegration = false;
      icons = true;

      settings = {
        multiplexer = "rex";
        # 等 rex hosts 配置好后，把远程 host 也列进 sesh 的会话选择。
        rex.all_hosts = true;
      };
    };
  };
}
