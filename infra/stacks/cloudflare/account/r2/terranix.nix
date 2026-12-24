{ lib, ... }:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;

  accountId = facts.cloudflare.account_id;

  buckets = facts.cloudflare.r2.buckets;
in
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/cloudflare/account/r2/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.cloudflare = {
      source = "cloudflare/cloudflare";
      version = "~> 5.0";
    };
  };

  provider.cloudflare = { };

  resource.cloudflare_r2_bucket.buckets = {
    for_each = buckets;

    account_id = accountId;
    name = lib.tf.ref "each.value";
  };

  import = map (key: {
    to = "cloudflare_r2_bucket.buckets[\"${key}\"]";
    id = "${accountId}/${buckets.${key}}/default";
  }) (builtins.attrNames buckets);
}
