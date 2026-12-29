{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.herdr-app;
in
{
  # 第三方 herdr-app mods（不由 Nix 管理；升级/换机按此清单重装）
  # - ChmaraX/herdr-nvim            → ~/.config/herdr-app/mods/herdr-nvim/, mods/herdr-nvim-header/
  #                                    （nvim 本体由 home/base/os/shell/nvim.nix 管理）
  # - ChmaraX/herdr-gitview         → ~/.config/herdr-app/mods/gitview/ + gitview-{agents,ask,diff,keys,mark,sidebar,tab,tracing}/
  # - DnzzL/herdr-automations       → ~/.config/herdr-app/mods/automations/, ~/.local/bin/herdr-automations,
  #                                    ~/.local/share/herdr-automations/, LaunchAgent dev.dnzzl.herdr-automations.plist

  config = lib.mkIf cfg.enable {
    home.packages = [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app
    ];

    home.file = {
      ".config/herdr-app/keys.json".source = ./herdr-app/keys.json;
      ".config/herdr-app/layouts/main-copy.json".source = ./herdr-app/main-copy.json;
    };
  };
}
