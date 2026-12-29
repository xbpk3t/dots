let
  agt = import ../hosts/nixos-vps/agt/meta.nix;
  svc = import ../lib/meta/facts/svc.nix;

  account_id = "96540bd100b82adba941163704660c31";
  agt_ip = agt.tailscale.ip;

  aRecord = name: content: proxied: comment: {
    id = null;
    inherit
      name
      content
      proxied
      comment
      ;
    type = "A";
    ttl = 1;
    priority = null;
  };
in
{
  cloudflare = {
    inherit account_id;
    zone_id = "1c07a1b84d8273f4dfa6c3adce513f94";
    r2_endpoint = "https://${account_id}.r2.cloudflarestorage.com";

    d1 = {
      docs = {
        id = "96375ee2-188f-44d4-ab16-eaa06828a4ac";
        name = "docs";
      };
      vscs = {
        id = "6f4f878f-4845-4801-9386-458c612f0a72";
        name = "vscs";
      };
    };

    r2.buckets = {
      docs = "docs";
      docs-wiki = "docs-wiki";
    };

    kv.namespaces = {
      docs-session = {
        id = "bb27afbe4c4b4083a126def401be39e3";
        title = "docs-session";
      };
    };
  };

  tailscale = {
    tailnet = "xbpk3t.github";
  };

  dns = {
    shared_records = {
      as = aRecord svc.services.openlist.domain agt_ip false "OpenList (ASMR, tailnet relay)";
      rsshub = (aRecord svc.services.rsshub.domain agt_ip false "RSSHub (tailnet relay)") // {
        id = "1eb043e1ffe747891513e47be11b0a6f";
      };
    };
  };
}
