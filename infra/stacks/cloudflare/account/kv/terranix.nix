{ lib, ... }:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;

  accountId = facts.cloudflare.account_id;
  namespaces = facts.cloudflare.kv.namespaces;
in
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/cloudflare/account/kv/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.cloudflare = {
      source = "cloudflare/cloudflare";
      version = "~> 5.0";
    };
  };

  provider.cloudflare = { };

  resource.cloudflare_workers_kv_namespace.namespaces = {
    for_each = namespaces;

    account_id = accountId;
    title = lib.tf.ref "each.value.title";
  };

  import = map (key: {
    to = "cloudflare_workers_kv_namespace.namespaces[\"${key}\"]";
    id = "${accountId}/${namespaces.${key}.id}";
  }) (builtins.attrNames namespaces);
}
