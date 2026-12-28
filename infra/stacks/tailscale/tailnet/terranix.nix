{ lib, ... }:
let
  facts = import ../../../facts.nix;
  infraLib = import ../../../terranix-lib.nix;

  fleet = import ../../../../lib/fleet { inherit lib; };
  tailscaleRoles = import ../../../../lib/meta/facts/tailscale.nix { inherit lib; };

  ports = import ../../../../lib/meta/facts/infra-ports.nix;

  phoneIp = "100.123.207.1";

  macosIp = fleet.nodes."macos-ws-mba".tailscale.ip;
  devIp = fleet.nodes."nixos-vps-dev".tailscale.ip;
  agtNode = fleet.nodes."nixos-vps-agt";
  agtIp = agtNode.tailscale.ip;

  owner = "xbpk3t@github";

  tailnetDnsSuffix = "tailf19540.ts.net";

  deviceRenames = {
    "macos-ws" = "macos-ws-mba";
    "nixos-wsl" = "nixos-wsl-gs";
  };

  renamedTargets = lib.attrValues deviceRenames;

  serviceDefs = [
    {
      key = "nezha";
      name = "svc:nezha";
      comment = "Nezha dashboard (HTTP over tailnet)";
      ports = [ "tcp:80" ];
    }
  ];
  serviceNames = map (svc: svc.name) serviceDefs;
  serviceResources = lib.listToAttrs (
    map (svc: lib.nameValuePair svc.key (removeAttrs svc [ "key" ])) serviceDefs
  );

  tagOwners = {
    "tag:vps" = [ owner ];
    "tag:ws" = [ owner ];
    "tag:svc" = [ owner ];
    "tag:exit" = [ owner ];
    "tag:hm" = [ owner ];
    "tag:ci" = [ owner ];
  };

  hosts = {
    "macos-ws-mba" = macosIp;
    "agt" = agtIp;
    "dev" = devIp;
    "nod-am" = phoneIp;
  };

  grants = [
    {
      src = [ "tag:ws" ];
      dst = [ "tag:vps" ];
      ip = [ "22" ];
    }
    {
      src = [ "tag:ws" ];
      dst = [ "agt" ];
      ip = [
        "80"
        "443"
      ];
    }
    {
      src = [ "tag:vps" ];
      dst = [ "agt" ];
      ip = [
        "80"
        "443"
      ];
    }
    # GitHub Actions ephemeral CI nodes: only the llm.lucc.dev relay on agt.
    {
      src = [ "tag:ci" ];
      dst = [ "agt" ];
      ip = [ "443" ];
    }
    {
      src = [ "agt" ];
      dst = [ "dev" ];
      ip = [
        "8082"
        (toString ports.daguCoordinatorPort)
      ];
    }
    # Dagu coordinator gRPC（dev）：mac worker 直连。
    {
      src = [ "tag:ws" ];
      dst = [ "dev" ];
      ip = [ (toString ports.daguCoordinatorPort) ];
    }
    # Magpie WebUI（dev host Caddy）。个人设备直连 dev，不走 agt relay。
    {
      src = [ "tag:ws" ];
      dst = [ "dev" ];
      ip = [ (toString ports.magpiePort) ];
    }
    {
      src = [
        "tag:ws"
        "tag:vps"
      ];
      dst = [ "dev" ];
      ip = [ (toString ports.gatusPort) ];
    }
    {
      src = [ "tag:ws" ];
      dst = [ "tag:ws" ];
      ip = [ "22" ];
    }
    {
      src = [ "tag:vps" ];
      dst = [ "tag:vps" ];
      ip = [ "22" ];
    }
    {
      src = [
        "tag:vps"
        "tag:ws"
      ];
      dst = [ "dev" ];
      ip = [ (toString ports.niks3Port) ];
    }
    {
      src = [ "tag:ws" ];
      dst = [ "dev" ];
      ip = [ (toString ports.hydraPort) ];
    }
    {
      src = [ "tag:vps" ];
      dst = [ "tag:svc" ];
      ip = [ "8008" ];
    }
    {
      src = [ "macos-ws-mba" ];
      dst = [ "tag:svc" ];
      ip = [ "8008" ];
    }
    {
      src = [ "tag:ws" ];
      dst = serviceNames;
      ip = [ "80" ];
    }
    {
      src = [ "nod-am" ];
      dst = [ "autogroup:internet" ];
      ip = [ "*" ];
      via = [ "tag:exit" ];
    }
    {
      src = [ "tag:hm" ];
      dst = [ "autogroup:internet" ];
      ip = [ "*" ];
      via = [ "tag:exit" ];
    }
    {
      src = [
        "macos-ws-mba"
        "tag:hm"
      ];
      dst = [ "agt" ];
      app = {
        "tailscale.com/cap/relay" = [ ];
      };
    }
    {
      src = [ "agt" ];
      dst = [ "macos-ws-mba" ];
      ip = [ "22" ];
    }
  ];

  derpMap = {
    OmitDefaultRegions = false;
    Regions = {
      "900" = {
        RegionID = 900;
        RegionCode = "agt";
        RegionName = "agt-sh";
        Nodes = [
          {
            Name = "900a";
            RegionID = 900;
            HostName = agtNode.derper.domain;
            IPv4 = agtNode.publicIpv4;
            DERPPort = 10043;
            STUNPort = 10078;
          }
        ];
      };
    };
  };

  aclFinal = {
    inherit
      tagOwners
      hosts
      grants
      derpMap
      ;

    autoApprovers = {
      exitNode = [ "tag:exit" ];
      services = lib.genAttrs serviceNames (_: [ "tag:svc" ]);
    };

    tests = [
      {
        src = "tag:ws";
        accept = [
          "tag:vps:22"
          "tag:ws:22"
          "agt:80"
          "agt:443"
          "dev:${toString ports.hydraPort}"
          "dev:${toString ports.magpiePort}"
          "dev:${toString ports.niks3Port}"
          "dev:${toString ports.gatusPort}"
          "dev:${toString ports.daguCoordinatorPort}"
        ]
        ++ map (name: "${name}:80") serviceNames;
        deny = [
          "tag:vps:80"
          "198.51.100.8:22"
        ];
      }
      {
        src = "agt";
        accept = [
          "dev:8082"
          "dev:${toString ports.daguCoordinatorPort}"
        ];
      }
      {
        src = "tag:vps";
        accept = [
          "tag:vps:22"
          "tag:svc:8008"
          "agt:80"
          "agt:443"
          "dev:${toString ports.niks3Port}"
          "dev:${toString ports.gatusPort}"
        ];
        deny = [
          "tag:ws:22"
          "dev:${toString ports.hydraPort}"
          "dev:${toString ports.magpiePort}"
        ];
      }
      {
        src = "macos-ws-mba";
        accept = [ "tag:svc:8008" ];
      }
      {
        src = "tag:ci";
        accept = [ "agt:443" ];
        deny = [
          "dev:8082"
          "dev:${toString ports.magpiePort}"
          "tag:vps:22"
          "tag:ws:22"
        ];
      }
      {
        src = "nod-am";
        accept = map (name: "${name}:80") serviceNames;
        deny = [ "tag:svc:8008" ];
      }
    ];
  };

  allowAllGrant = {
    src = [ "*" ];
    dst = [ "*" ];
    ip = [ "*" ];
  };

  aclTagging = aclFinal // {
    grants = [ allowAllGrant ] ++ aclFinal.grants;
    tests = [ ];
  };

  hclStringLiteral = text: builtins.toJSON text;
  asHclString = acl: hclStringLiteral (builtins.toJSON acl);

  joinKeyPolicy = {
    reusable = true;
    ephemeral = false;
    preauthorized = false;
    expiry = 7776000;
    depends_on = [ "tailscale_acl.main" ];
  };

  deviceCapabilityTags = {
    nixos-vps-dev = [
      "tag:exit"
      "tag:svc"
    ];
    hm-lightvela = [ "tag:hm" ];
    macos-ws-mba = [ ];
    nixos-vps-agt = [ ];
    nixos-wsl-gs = [ ];
  };

  tfName = lib.replaceStrings [ "-" ] [ "_" ];

  devices = lib.mapAttrs' (
    name: capabilityTags:
    let
      node = fleet.nodes.${name};
      role = tailscaleRoles.roleInfo node.tailscale.role;
    in
    lib.nameValuePair (node.tailscale.hostname or name) {
      tags = capabilityTags ++ [ role.tag ];
    }
  ) deviceCapabilityTags;

  # subtractLists e list = list 中不在 e 里的元素 → "rename 目标必须都存在于 devices"。
  missingRenameTargets = lib.subtractLists (lib.attrNames devices) renamedTargets;
in
assert lib.assertMsg (missingRenameTargets == [ ])
  "tailnet terranix: deviceRenames targets missing from managed devices: ${lib.concatStringsSep ", " missingRenameTargets}";
assert lib.assertMsg (lib.all (
  grant: !(lib.elem "*" (grant.src or [ ])) && !(lib.elem "*" (grant.dst or [ ]))
) aclFinal.grants) "tailnet terranix: wildcard grant leaked into aclFinal";
assert lib.assertMsg (lib.elem allowAllGrant aclTagging.grants)
  "tailnet terranix: aclTagging must include the explicit wildcard grant";
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/tailscale/tailnet/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.tailscale = {
      source = "tailscale/tailscale";
      version = "~> 0.18";
    };
  };

  variable.tailscale_acl_allow_all = {
    type = "bool";
    default = false;
    description = "Keep the legacy *→* grant while devices are tagged and re-authenticated. Default false = least-privilege ACL.";
  };

  provider.tailscale = {
    tailnet = facts.tailscale.tailnet;
  };

  resource = {
    tailscale_acl.main = {
      acl = lib.tf.ref "var.tailscale_acl_allow_all ? ${asHclString aclTagging} : ${asHclString aclFinal}";
    };

    tailscale_dns_preferences.main = {
      magic_dns = true;
    };

    tailscale_service = serviceResources;

    tailscale_tailnet_key = {
      vps_join = joinKeyPolicy // {
        tags = [ tailscaleRoles.roles.vps.tag ];
      };
      ws_join = joinKeyPolicy // {
        tags = [ tailscaleRoles.roles.ws.tag ];
      };
      hm_join = joinKeyPolicy // {
        tags = [
          tailscaleRoles.roles.vps.tag
          "tag:hm"
        ];
      };
    };

    tailscale_device_tags = lib.mapAttrs' (
      device: cfg:
      lib.nameValuePair (tfName device) {
        device_id = lib.tf.ref "data.tailscale_device.servers[\"${device}\"].id";
        inherit (cfg) tags;
        depends_on = [ "tailscale_acl.main" ];
      }
    ) devices;

    tailscale_device_key.servers = {
      for_each = lib.tf.ref "data.tailscale_device.servers";
      device_id = lib.tf.ref "each.value.id";
      key_expiry_disabled = true;
      lifecycle = {
        prevent_destroy = true;
      };
    };
  };

  data.tailscale_device.servers = {
    for_each = lib.genAttrs (lib.attrNames devices) (_: true);

    name = "\${each.key}.${tailnetDnsSuffix}";
  };

  moved = lib.concatMap (
    device:
    let
      oldName = lib.findFirst (old: deviceRenames.${old} == device) null (lib.attrNames deviceRenames);
      keyFrom =
        if oldName != null then
          "tailscale_device_key.servers[\"${oldName}\"]"
        else
          "tailscale_device_key.devices[\"${device}\"]";
      tagsFrom =
        if oldName != null then
          "tailscale_device_tags.${tfName oldName}"
        else
          "tailscale_device_tags.devices[\"${device}\"]";
    in
    [
      {
        from = keyFrom;
        to = "tailscale_device_key.servers[\"${device}\"]";
      }
      {
        from = tagsFrom;
        to = "tailscale_device_tags.${tfName device}";
      }
    ]
  ) (lib.attrNames devices);

  output = {
    vps_join_key = {
      value = lib.tf.ref "tailscale_tailnet_key.vps_join.key";
      sensitive = true;
    };
    ws_join_key = {
      value = lib.tf.ref "tailscale_tailnet_key.ws_join.key";
      sensitive = true;
    };
    hm_join_key = {
      value = lib.tf.ref "tailscale_tailnet_key.hm_join.key";
      sensitive = true;
    };
  };
}
