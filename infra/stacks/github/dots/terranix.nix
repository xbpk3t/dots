{ lib, ... }:
let
  facts = import ../../../facts.nix;
  infraLib = import ../../../terranix-lib.nix;

  repository = "dots";

  preCommitWorkflow = builtins.readFile ../../../../.github/workflows/pre-commit.yml;
  tfPlanWorkflow = builtins.readFile ../../../../.github/workflows/tf-plan.yml;
  flakeCheckWorkflow = builtins.readFile ../../../../.github/workflows/flake-check.yml;
  stackTaskfile = builtins.readFile ../../../taskfile/Taskfile.stack.yml;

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

  requiredChecks = [
    {
      context = "pre-commit";
      workflowText = preCommitWorkflow;
    }
    {
      context = "infra-gate";
      workflowText = tfPlanWorkflow;
    }
  ];
  workflowSystems = lib.unique (
    builtins.foldl' (
      acc: line:
      let
        matched = builtins.match ".*- system: ([A-Za-z0-9_-]+).*" line;
      in
      if matched == null then acc else acc ++ [ (builtins.head matched) ]
    ) [ ] (lib.splitString "\n" flakeCheckWorkflow)
  );
  githubActionsIntegrationId = 15368;
  requiredCheckContexts =
    map (check: check.context) requiredChecks
    ++ map (system: "flake-check (${system})") workflowSystems;
  requiredCheckSpecs = map (context: {
    inherit context;
    integration_id = githubActionsIntegrationId;
  }) requiredCheckContexts;
  repositoryAdminRoleId = 5;

  missingCheckMarkers = lib.filter (
    check: !(lib.hasInfix "name: ${check.context}" check.workflowText)
  ) requiredChecks;
  missingSecretBindings = lib.filter (
    name: !(lib.hasInfix "TF_VAR_${name}:" stackTaskfile)
  ) secretNames;
  taskfileVarNames = lib.unique (
    builtins.foldl' (
      acc: line:
      let
        matched = builtins.match ".*TF_VAR_([A-Za-z0-9_]+):.*" line;
      in
      if matched == null then acc else acc ++ [ (builtins.head matched) ]
    ) [ ] (lib.splitString "\n" stackTaskfile)
  );
  unexpectedTaskfileVars = lib.subtractLists secretNames taskfileVarNames;
in
assert lib.assertMsg (missingCheckMarkers == [ ])
  "github terranix: required checks missing from workflows: ${
    lib.concatStringsSep ", " (map (c: c.context) missingCheckMarkers)
  }";
assert lib.assertMsg (
  workflowSystems != [ ] && lib.hasInfix "name: flake-check (" flakeCheckWorkflow
) "github terranix: flake-check workflow must expose its matrix job name";
assert lib.assertMsg (missingSecretBindings == [ ])
  "github terranix: Taskfile.stack.yml missing TF_VAR_* bindings for: ${lib.concatStringsSep ", " missingSecretBindings}";
assert lib.assertMsg (unexpectedTaskfileVars == [ ])
  "github terranix: Taskfile.stack.yml has undeclared TF_VAR_*: ${lib.concatStringsSep ", " unexpectedTaskfileVars}";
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
          actor_id = repositoryAdminRoleId;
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
          required_check = requiredCheckSpecs;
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
