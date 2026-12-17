# Login items / launchd 白名单：不在白名单里的 legacy LaunchAgents/Daemons 一律 disable。
#
# 覆盖 ~/Library/LaunchAgents、/Library/LaunchAgents、/Library/LaunchDaemons 中的 plist
# （包括 nix-darwin 用 /bin/sh 包装的 launchers 之外的第三方项，例如 Google Updater/Keystone）。
# 不覆盖 BTM app/background tasks（SMAppService）：macOS 只允许 MDM 的
# com.apple.servicemanagement payload 管理它们（allowmanualinstall=false），CLI 没有写入口；
# Chrome background tasks 由 privacy.nix 的 Chrome policy 处理。
#
# SIP on 下 launchd 每次启动会丢弃 disable override，所以用 root LaunchDaemon
# RunAtLoad + 每 5 分钟重放；activation 时立刻执行一次。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  loginItems = pkgs.writeShellApplication {
    name = "dots-login-items";
    text = ''
      uid="$(/usr/bin/id -u -- ${lib.escapeShellArg config.system.primaryUser})"
      home="$(/usr/bin/dscl . -read /Users/${config.system.primaryUser} NFSHomeDirectory | /usr/bin/awk '{print $2}')"

      is_allowed() {
        case "$1" in
          com.apple.*) return 0 ;;
          org.nixos.*) return 0 ;;
          org.nix-community.home.*) return 0 ;;
          systems.determinate.*) return 0 ;;
          local.dots.*) return 0 ;;
          local.nezha.agent | local.mihomo.tun | local.nix.prune.generations | local.dagu.scheduler | com.tailscale.tailscaled) return 0 ;;
          *) return 1 ;;
        esac
      }

      scan() {
        _domain="$1"
        _dir="$2"
        [ -d "$_dir" ] || return 0
        for _plist in "$_dir"/*.plist; do
          [ -e "$_plist" ] || continue
          _label="$(/usr/libexec/PlistBuddy -c 'Print :Label' "$_plist" 2>/dev/null)" || continue
          [ -n "$_label" ] || continue
          if ! is_allowed "$_label"; then
            /bin/launchctl disable "$_domain/$_label" >/dev/null 2>&1 || true
            /bin/launchctl bootout "$_domain/$_label" >/dev/null 2>&1 || true
          fi
        done
      }

      scan system /Library/LaunchDaemons
      scan "gui/$uid" /Library/LaunchAgents
      scan "gui/$uid" "$home/Library/LaunchAgents"
    '';
  };
in
{
  system.activationScripts.extraActivation.text = lib.mkAfter ''
    ${loginItems}/bin/dots-login-items || true
  '';

  launchd.daemons.dots-login-items = {
    command = "${loginItems}/bin/dots-login-items";
    serviceConfig = {
      Label = "local.dots.login-items";
      RunAtLoad = true;
      StartInterval = 300;
      Nice = 10;
      ProcessType = "Background";
      StandardOutPath = "/var/log/dots-login-items.log";
      StandardErrorPath = "/var/log/dots-login-items.log";
    };
  };
}
