{ lib, ... }:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;

  mkRecord =
    {
      id ? null,
      name,
      type,
      content,
      ttl ? 1,
      proxied ? true,
      comment ? null,
      priority ? null,
    }:
    {
      inherit
        id
        name
        type
        content
        ttl
        proxied
        comment
        priority
        ;
    };

  fleet = import ../../../../../lib/fleet { inherit lib; };
  serviceDomains = import ../../../../../lib/meta/facts/service-domains.nix;
  derpRecords = lib.mapAttrs' (
    _name: node:
    lib.nameValuePair node.derper.dnsKey (mkRecord {
      name = node.derper.domain;
      type = "A";
      content = node.publicIpv4;
      proxied = false;
      comment =
        if node.derper.dnsComment != null then node.derper.dnsComment else "Tailscale DERP (${_name})";
    })
  ) fleet.derperNodes;

  manualRecords = {
    blog = mkRecord {
      id = "db66877fcacde96aa9844c8a91ec3a16";
      name = "blog.lucc.dev";
      type = "AAAA";
      content = "100::";
    };
    cdn = mkRecord {
      id = "68bf0f40f96ff96acbd75a119e988750";
      name = "cdn.lucc.dev";
      type = "CNAME";
      content = "public.r2.dev";
    };
    docs = mkRecord {
      id = "056c4cc7e02dfac9d69c9ff02d522314";
      name = "docs.lucc.dev";
      type = "AAAA";
      content = "100::";
    };
    root = mkRecord (
      {
        id = "01663f7a1946bf5b32ab169b39fc2940";
        name = "lucc.dev";
        comment = "Worker route lucc.dev/* -> me (apex placeholder)";
      }
      // workerRoutePlaceholder
    );
    mx_route3 = mkRecord {
      id = "3bfffe44f3323a9fdbbb8b455622f113";
      name = "lucc.dev";
      type = "MX";
      content = "route3.mx.cloudflare.net";
      proxied = false;
      priority = 51;
    };
    mx_route2 = mkRecord {
      id = "3cbcaf3176b7ea868a57dd13f47512c7";
      name = "lucc.dev";
      type = "MX";
      content = "route2.mx.cloudflare.net";
      proxied = false;
      priority = 38;
    };
    mx_route1 = mkRecord {
      id = "e16cff5af9f8ec1e705fff3020a654f5";
      name = "lucc.dev";
      type = "MX";
      content = "route1.mx.cloudflare.net";
      proxied = false;
      priority = 67;
    };
    dkim = mkRecord {
      id = "650591690a857966f1ca8242f4108ab3";
      name = "cf2024-1._domainkey.lucc.dev";
      type = "TXT";
      content = "\"v=DKIM1; h=sha256; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAiweykoi+o48IOGuP7GR3X0MOExCUDY/BCRHoWBnh3rChl7WhdyCxW3jgq1daEjPPqoi7sJvdg5hEQVsgVRQP4DcnQDVjGMbASQtrY4WmB1VebF+RPJB2ECPsEDTpeiI5ZyUAwJaVX7r6bznU67g7LvFq35yIo4sdlmtZGV+i0H4cpYH9+3JJ78k\" \"m4KXwaf9xUJCWF6nxeD+qG6Fyruw1Qlbds2r85U9dkNDVAS3gioCvELryh1TxKGiVTkg4wqHTyHfWsp7KD3WQHYJn0RyfJJu6YEmL77zonn7p2SRMvTMP3ZEXibnC9gz3nnhR6wcYL8Q7zXypKTMD58bTixDSJwIDAQAB\"";
      proxied = false;
    };
    spf = mkRecord {
      id = "8eadaa51a16abe012878207f99ae5d33";
      name = "lucc.dev";
      type = "TXT";
      content = "\"v=spf1 include:_spf.mx.cloudflare.net ~all\"";
      proxied = false;
    };
    resend_dkim = mkRecord {
      name = "resend._domainkey.lucc.dev";
      type = "TXT";
      content = "\"p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQC69e0Mgo4lRgwamQa9h4mCcgeDMJc6a89WQW7ew95voT5+hBWE/+fYdZTxDNjRRsx604xZh2OJg8TrpOnoMU0NGxwIC3+V43hzrp8hH5goO8ixMNmDdg+KQP+ivBpYJa2K+rDeCnSY4NfTwt28gqQ83V7/tu7YBe9Wc6G+yef71QIDAQAB\"";
      proxied = false;
    };
    resend_spf_rsend = mkRecord {
      name = "rsend.lucc.dev";
      type = "CNAME";
      content = "rsend.forge.rmta.net";
      proxied = false;
    };
    resend_spf_send = mkRecord {
      name = "send.lucc.dev";
      type = "CNAME";
      content = "send.forge.rmta.net";
      proxied = false;
    };
    resend_dmarc = mkRecord {
      name = "_dmarc.lucc.dev";
      type = "TXT";
      content = "\"v=DMARC1; p=none;\"";
      proxied = false;
    };
  };

  relayRecords = {
    llm = mkRecord {
      name = "llm.${facts.cloudflare.zone_name}";
      type = "A";
      content = fleet.nodes."nixos-vps-agt".tailscale.ip;
      proxied = false;
      comment = "LLM gateway (tailnet relay, kernel TCP)";
    };
  };

  uiRecords = lib.mapAttrs' (
    name: host:
    lib.nameValuePair name (mkRecord {
      name = host;
      type = "A";
      content = fleet.nodes."nixos-vps-agt".tailscale.ip;
      proxied = false;
      comment = "Dev UI ${name} (tailnet relay)";
    })
  ) serviceDomains.devUi;

  recordLayers = [
    {
      name = "shared";
      records = facts.dns.shared_records;
    }
    {
      name = "derp";
      records = derpRecords;
    }
    {
      name = "manual";
      records = manualRecords;
    }
    {
      name = "relay";
      records = relayRecords;
    }
    {
      name = "ui";
      records = uiRecords;
    }
  ];
  allRecordKeys = lib.concatMap (layer: builtins.attrNames layer.records) recordLayers;
  duplicateRecordKeys = lib.unique (
    builtins.filter (key: (lib.count (candidate: candidate == key) allRecordKeys) > 1) allRecordKeys
  );
  records = lib.foldl' (acc: layer: acc // layer.records) { } recordLayers;
  importable = lib.filterAttrs (_: record: record.id != null) records;

  workerRoutePlaceholder = {
    type = "AAAA";
    content = "100::";
  };
in
assert lib.assertMsg (duplicateRecordKeys == [ ])
  "dns terranix: duplicate record keys across layers: ${lib.concatStringsSep ", " duplicateRecordKeys}";
assert lib.assertMsg (
  records.root.type == workerRoutePlaceholder.type
  && records.root.content == workerRoutePlaceholder.content
  && records.root.proxied
) "dns terranix: root record must stay the proxied AAAA placeholder for the Worker route";
assert lib.assertMsg (serviceDomains.zone == facts.cloudflare.zone_name)
  "dns terranix: service-domains zone ${serviceDomains.zone} != cloudflare zone ${facts.cloudflare.zone_name}";
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/cloudflare/lucc.dev/dns/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.cloudflare = {
      source = "cloudflare/cloudflare";
      version = "~> 5.0";
    };
  };

  provider.cloudflare = { };

  resource.cloudflare_dns_record.records = {
    for_each = records;

    zone_id = facts.cloudflare.zone_id;
    name = lib.tf.ref "each.value.name";
    ttl = lib.tf.ref "each.value.ttl";
    type = lib.tf.ref "each.value.type";
    content = lib.tf.ref "each.value.content";
    proxied = lib.tf.ref "each.value.proxied";
    comment = lib.tf.ref "each.value.comment";
    priority = lib.tf.ref "each.value.priority";
  };

  import = map (key: {
    to = "cloudflare_dns_record.records[\"${key}\"]";
    id = "${facts.cloudflare.zone_id}/${importable.${key}.id}";
  }) (builtins.attrNames importable);

  moved = [
    {
      from = "cloudflare_dns_record.rsshub_lucc_dev_a_09";
      to = "cloudflare_dns_record.records[\"rsshub\"]";
    }
    {
      from = "cloudflare_dns_record.blog_lucc_dev_cname_12";
      to = "cloudflare_dns_record.records[\"blog\"]";
    }
    {
      from = "cloudflare_dns_record.cdn_lucc_dev_cname_13";
      to = "cloudflare_dns_record.records[\"cdn\"]";
    }
    {
      from = "cloudflare_dns_record.docs_lucc_dev_cname_14";
      to = "cloudflare_dns_record.records[\"docs\"]";
    }
    {
      from = "cloudflare_dns_record.lucc_dev_cname_16";
      to = "cloudflare_dns_record.records[\"root\"]";
    }
    {
      from = "cloudflare_dns_record.lucc_dev_mx_19";
      to = "cloudflare_dns_record.records[\"mx_route3\"]";
    }
    {
      from = "cloudflare_dns_record.lucc_dev_mx_20";
      to = "cloudflare_dns_record.records[\"mx_route2\"]";
    }
    {
      from = "cloudflare_dns_record.lucc_dev_mx_21";
      to = "cloudflare_dns_record.records[\"mx_route1\"]";
    }
    {
      from = "cloudflare_dns_record.cf2024_1_domainkey_lucc_dev_txt_22";
      to = "cloudflare_dns_record.records[\"dkim\"]";
    }
    {
      from = "cloudflare_dns_record.lucc_dev_txt_23";
      to = "cloudflare_dns_record.records[\"spf\"]";
    }
    {
      from = "cloudflare_dns_record.dp_lucc_dev_aaaa_24";
      to = "cloudflare_dns_record.records[\"dp\"]";
    }
  ];
}
