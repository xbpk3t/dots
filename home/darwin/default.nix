{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.darwin.baseline;
in
{
  options.modules.darwin.baseline.enable =
    lib.mkEnableOption "darwin base packages (nerd font + app targets + lfz)";

  imports = [ (inputs.import-tree ../base) ];

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.nerd-fonts.jetbrains-mono
    ];

    # 让 hm 生成并管理 ~/Applications/Home Manager Apps 下的 .app，之前需要使用 mac-app-util 这个flake来实现该操作，现在hm本身支持该操作了
    # 注意 linkApps 和 copyApps 是互斥的，而hm通常默认启用 linkApps，且linkApps 有时确无法确保 spotlight确定可以index到相应APP，所以这里显式关闭 linkApps，只保留 copyApps
    # https://mynixos.com/options/targets.darwin.linkApps
    targets.darwin.linkApps.enable = false;
    targets.darwin.copyApps.enable = true;

    programs.zsh.initContent = lib.mkAfter ''
      lfz() {
        {
          launchctl list | awk -v u="$(id -u)" 'NR>1 && $3 {print "gui/" u "/" $3}'
          sudo launchctl list | awk 'NR>1 && $3 {print "system/" $3}'
        } \
          | sort -u \
          | fzf --prompt='launchd > ' \
              --preview='launchctl print {} 2>/dev/null || sudo launchctl print {} 2>/dev/null'
      }
    '';
  };
}
