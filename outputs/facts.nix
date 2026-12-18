{
  config,
  lib,
  mylib,
}:
let
  # 配置层事实（求值后）：实际 enabled systemd units + firewall。
  # 只读、惰性：访问 fleetFactsView.<host> 时才求值那一台。
  # sm/darwin 没有对应 option 时返回 null，而不是让求值失败。
  hostFacts =
    cfg:
    let
      c = cfg.config;
      enabledSystemdServices =
        if (c ? systemd) && (c.systemd ? services) then
          lib.attrNames (lib.filterAttrs (_: svc: svc.enable or true) c.systemd.services)
        else
          null;
      firewall =
        if (c ? networking) && (c.networking ? firewall) then
          {
            enable = c.networking.firewall.enable or null;
            allowedTCPPorts = c.networking.firewall.allowedTCPPorts or [ ];
            allowedUDPPorts = c.networking.firewall.allowedUDPPorts or [ ];
            interfaces = lib.mapAttrs (_: iface: {
              allowedTCPPorts = iface.allowedTCPPorts or [ ];
              allowedUDPPorts = iface.allowedUDPPorts or [ ];
            }) (c.networking.firewall.interfaces or { });
          }
        else
          null;
    in
    {
      schemaVersion = 1;
      hostName = c.networking.hostName or null;
      inherit enabledSystemdServices firewall;
    };

  # home 先合并，system/nixos/darwin 后覆盖：sm 节点同时有 systemConfig 和
  # standalone home，二者同名，必须让系统层事实赢。
  fleetFactsView = lib.mapAttrs (_: hostFacts) (
    (config.flake.homeConfigurations or { })
    // (config.flake.nixosConfigurations or { })
    // (config.flake.systemConfigs or { })
    // (config.flake.darwinConfigurations or { })
  );
in
{
  inherit hostFacts fleetFactsView;

  # 跨 Nix / Terraform 共享的 infra facts，见 infra/facts.nix。
  # terranix stack 直接 import 该文件；这个 flake 输出只用于调试/查看。
  infraFacts = import ../infra/facts.nix;

  # 配置层事实（求值后）：实际 enabled systemd units + firewall。
  # 用 `nix eval --impure --json .#fleetFacts.<host>` 读取；只读、惰性。
  fleetFacts = fleetFactsView;

  # 机读 fleet 清单（调试/外部消费）。
  # infra 的 DNS/Tailscale terranix 直接 import lib/fleet，不依赖这个输出。
  fleetMetadata = {
    derpNodes = lib.mapAttrs (_name: node: {
      publicIpv4 = node.publicIpv4 or null;
      domain = node.derper.domain;
      dnsKey = node.derper.dnsKey or null;
      dnsComment = node.derper.dnsComment or null;
    }) mylib.fleet.derperNodes;
  };
}
