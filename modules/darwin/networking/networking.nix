{
  lib,
  hostMeta,
  config,
  ...
}:
let
  inherit (hostMeta) hostName;
  cfg = config.modules.darwin.networking;
in
{
  options.modules.darwin.networking.enable = lib.mkEnableOption "Darwin networking settings";

  config.networking = lib.mkIf cfg.enable {
    # 主机名体系：networking.hostName 由 den.batteries.hostname 注入；
    # computerName / localHostName 仍统一 sink 到 hostMeta.hostName。
    computerName = lib.mkDefault hostName;
    localHostName = lib.mkDefault hostName;

    # FQDN / domain：明确不设。
    # 本机 hostname -f 就是裸 hostName（macos-ws，无真实域名），且 /etc/hosts 只有 loopback。
    # 若误设 fqdn/domain，会污染解析（假域名后缀 + 影响 scutil/服务发现），故留默认。

    # 显式列出 nix-darwin 要托管的网络服务。
    # 当前（networksetup -listallnetworkservices）启用的仅 Wi-Fi 与 Thunderbolt Bridge；
    # 留空=让 nix-darwin 自动发现。手动列反而在接口名变化时产生失配告警，故不设。

    # DHCP client identifier（请求 DHCP 时向服务器声明的标识）。
    # macOS 默认以网卡 MAC 生成；不显式设 = 用默认，避免换网卡/虚拟接口时 identifier 突变。

    # DNS 服务器列表：保持空，交给系统/路由器/TUN(mihomo) 下发。
    # 若在此 hardcode 公共 DNS，会与 mihomo fake-ip 分流的 DNS 语义冲突，故不强制。
    dns = lib.mkDefault [ ];

    search = lib.mkDefault [ ];

    wakeOnLan = {
      # 关闭网络唤醒：本机无远端唤醒需求，
      # 且 WoL 依赖以太网可达，当前主力走 Wi-Fi/mihomo，开了只会发无用广播。
      enable = false;
    };

    # [Can't enable firewall via nix-darwin · Issue #1243 · nix-darwin/nix-darwin](https://github.com/nix-darwin/nix-darwin/issues/1243)
    # [networking.applicationFirewall - MyNixOS](https://mynixos.com/nix-darwin/options/networking.applicationFirewall)
    #
    # macOS 应用防火墙（socketfilterfw）。nix-darwin ≥ PR1520 支持，驱动
    # `socketfilterfw --setglobalstate on / --setstealthmode on`。
    # 默认 null 表示"不触碰该状态"，只有显式 true/false 才执行对应命令。
    # 需本机 nix-darwin lock rev 已合并该模块（4cff07d 树内已含
    # modules/networking/applicationFirewall.nix）。
    applicationFirewall = {
      enable = true;
      enableStealthMode = true; # 隐身模式：不响应 ICMP 探测，内网主机不可枚举到本机监听
    };
  };
}
