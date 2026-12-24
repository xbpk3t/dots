_:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;
in
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/cloudflare/lucc.dev/workers/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.cloudflare = {
      source = "cloudflare/cloudflare";
      version = "~> 5.0";
    };
  };

  provider.cloudflare = { };

  resource.cloudflare_workers_custom_domain.music = {
    account_id = facts.cloudflare.account_id;
    zone_id = facts.cloudflare.zone_id;
    hostname = "music.lucc.dev";
    service = "music";
  };
}
