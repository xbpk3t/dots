{
  config,
  lib,
  mylib,
}:
let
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

  fleetFacts = lib.mapAttrs (_: hostFacts) (
    (config.flake.homeConfigurations or { })
    // (config.flake.nixosConfigurations or { })
    // (config.flake.systemConfigs or { })
    // (config.flake.darwinConfigurations or { })
  );
in
{
  infraFacts = import ../infra/facts.nix;

  inherit fleetFacts;

  fleetMetadata = {
    derpNodes = lib.mapAttrs (_name: node: {
      publicIpv4 = node.publicIpv4 or null;
      domain = node.derper.domain;
      dnsKey = node.derper.dnsKey or null;
      dnsComment = node.derper.dnsComment or null;
    }) mylib.fleet.derperNodes;
  };
}
