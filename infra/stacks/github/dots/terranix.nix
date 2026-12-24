{ lib, ... }:
let
  facts = import ../../../facts.nix;
  infraLib = import ../../../terranix-lib.nix;

  repository = "dots";

  secretNames = [
    "CF_R2_AK"
    "CF_R2_SK"
    "CLOUDFLARE_API_TOKEN"
    "TAILSCALE_API_KEY"
    "INFRA_GITHUB_TOKEN"
    "UPDATE_FLAKE_LOCK_PAT"
    "OPENCODE_API_KEY"
  ];
  secretResource = name: "secret_${name}";
in
{
  terraform = infraLib.mkTerraform {
    stateKey = "homelab/github/dots/terraform.tfstate";
    r2Endpoint = facts.cloudflare.r2_endpoint;
    providers.github = {
      source = "integrations/github";
      version = "~> 6.12";
    };
  };

  provider.github = { };

  resource = {
    github_repository_ruleset.main = {
      inherit repository;
      name = "main";
      target = "branch";
      enforcement = "active";

      conditions = {
        ref_name = {
          include = [ "~DEFAULT_BRANCH" ];
          exclude = [ ];
        };
      };

      bypass_actors = [
        {
          actor_id = 5;
          actor_type = "RepositoryRole";
          bypass_mode = "always";
        }
      ];

      rules = {
        deletion = true;
        non_fast_forward = true;
        pull_request = {
          allowed_merge_methods = [
            "merge"
            "squash"
            "rebase"
          ];
          dismiss_stale_reviews_on_push = false;
          require_code_owner_review = false;
          require_last_push_approval = false;
          required_approving_review_count = 0;
          required_review_thread_resolution = false;
        };
        required_status_checks = {
          strict_required_status_checks_policy = true;
          do_not_enforce_on_create = false;
          required_check = [
            {
              context = "pre-commit";
              integration_id = 15368;
            }
            {
              context = "infra-gate";
              integration_id = 15368;
            }
            {
              context = "flake-check (x86_64-linux)";
              integration_id = 15368;
            }
            {
              context = "flake-check (aarch64-darwin)";
              integration_id = 15368;
            }
          ];
        };
      };
    };

    github_actions_secret = builtins.listToAttrs (
      map (name: {
        name = secretResource name;
        value = {
          inherit repository;
          secret_name = name;
          value = lib.tf.ref "var.${name}";
        };
      }) secretNames
    );

    github_actions_variable.infra_auto_apply = {
      inherit repository;
      variable_name = "INFRA_AUTO_APPLY";
      value = "true";
    };
  };

  variable = builtins.listToAttrs (
    map (name: {
      inherit name;
      value = {
        type = "string";
        sensitive = true;
        validation = [
          {
            condition = lib.tf.ref "length(var.${name}) > 0";
            error_message = "${name} 需要由 sops/环境变量注入非空值";
          }
        ];
      };
    }) secretNames
  );

  import = [
    {
      to = "github_repository_ruleset.main";
      id = "${repository}:20791042";
    }
  ]
  ++ map (name: {
    to = "github_actions_secret.${secretResource name}";
    id = "${repository}:${name}";
  }) secretNames
  ++ [
    {
      to = "github_actions_variable.infra_auto_apply";
      id = "${repository}:INFRA_AUTO_APPLY";
    }
  ];
}
