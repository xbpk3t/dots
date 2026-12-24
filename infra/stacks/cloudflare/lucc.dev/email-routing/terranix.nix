_:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;

  zoneId = facts.cloudflare.zone_id;
in
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/cloudflare/lucc.dev/email-routing/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.cloudflare = {
      source = "cloudflare/cloudflare";
      version = "~> 5.0";
    };
  };

  provider.cloudflare = { };

  resource.cloudflare_email_routing_rule.forward_me = {
    zone_id = zoneId;
    name = "Rule created at 2025-02-20T06:52:34.085Z";
    enabled = true;
    priority = 0;

    matchers = [
      {
        type = "literal";
        field = "to";
        value = "me@lucc.dev";
      }
    ];

    actions = [
      {
        type = "forward";
        value = [ "jeffcottlu@gmail.com" ];
      }
    ];
  };

  import = [
    {
      to = "cloudflare_email_routing_rule.forward_me";
      id = "1c07a1b84d8273f4dfa6c3adce513f94/ed10843353a6484e8b0036a67928b634";
    }
  ];
}
