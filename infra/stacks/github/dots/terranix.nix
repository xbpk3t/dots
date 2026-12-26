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
    "LLM_GATEWAY"
    "TS_OAUTH_CLIENT_ID"
    "TS_OAUTH_SECRET"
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

  hasJobName =
    workflowText: context:
    lib.any (line: line == "    name: ${context}") (lib.splitString "\n" workflowText);
  missingCheckMarkers = lib.filter (
    check: !(hasJobName check.workflowText check.context)
  ) requiredChecks;

  parseTaskfileEnvs =
    lines:
    let
      step =
        state: line:
        let
          taskMatch = builtins.match "  ([A-Za-z0-9_-]+):" line;
          keyMatch = builtins.match "      ([A-Za-z0-9_]+):.*" line;
        in
        if line == "    env:" then
          state // { inEnv = true; }
        else if taskMatch != null then
          state
          // {
            currentTask = builtins.head taskMatch;
            inEnv = false;
          }
        else if state.inEnv && keyMatch != null then
          let
            key = builtins.head keyMatch;
          in
          state
          // {
            envs = state.envs // {
              ${state.currentTask} = (state.envs.${state.currentTask} or [ ]) ++ [ key ];
            };
          }
        else if state.inEnv && !(lib.hasPrefix "      " line) then
          state // { inEnv = false; }
        else
          state;
    in
    (builtins.foldl' step {
      currentTask = null;
      inEnv = false;
      envs = { };
    } lines).envs;
  taskfileEnvs = parseTaskfileEnvs (lib.splitString "\n" stackTaskfile);
  requiredEnvTasks = [
    "plan-stack"
    "drift"
    "plan-tag"
    "apply"
  ];
  missingSecretBindings = lib.unique (
    lib.concatMap (
      task:
      let
        bound = taskfileEnvs.${task} or [ ];
      in
      map (name: "${task}:${name}") (
        lib.filter (name: !(builtins.elem "TF_VAR_${name}" bound)) secretNames
      )
    ) requiredEnvTasks
  );
  taskfileVarNames = lib.unique (
    lib.concatMap (
      task:
      map (key: lib.removePrefix "TF_VAR_" key) (
        lib.filter (key: lib.hasPrefix "TF_VAR_" key) (taskfileEnvs.${task} or [ ])
      )
    ) requiredEnvTasks
  );
  unexpectedTaskfileVars = lib.subtractLists secretNames taskfileVarNames;

  # Archon SDLC pack 的 issue label；上游是 bundled pack 的 `.shared/labels.ts` PACK_LABELS。
  # pack 升级改了颜色/描述时同步这里并重跑 task tf:terranix。
  # pack 的 repo.label.ensure 只在 label 缺失时创建，不会覆盖这里声明的已存在 label。
  # 既有 label 的颜色按 GitHub 返回值保留大小写，避免 import 后 plan 出现无意义 diff。
  packLabels = {
    "archon-ready" = {
      color = "0e8a16";
      description = "Triage: ready to deliver";
    };
    "archon-plan" = {
      color = "1d76db";
      description = "Triage: ready; a plan comes before delivery";
    };
    "archon-investigate" = {
      color = "c5def5";
      description = "Triage: ready; an investigation comes before delivery";
    };
    "archon-split" = {
      color = "bfdadc";
      description = "Triage: ready; a large item to split into issues, because one work item would not work";
    };
    "archon-prd" = {
      color = "006b75";
      description = "Split: a PRD split into issues; open until its hypothesis has a verdict";
    };
    "archon-needs-contract" = {
      color = "d93f0b";
      description = "Triage: no route can start until the author answers its questions";
    };
    "archon-blocked" = {
      color = "b60205";
      description = "Triage: a prerequisite or human decision must land first";
    };
    "archon-close" = {
      color = "6a737d";
      description = "Triage: a duplicate, or already delivered";
    };
    "archon-type-bug" = {
      color = "d73a4a";
      description = "Triage: something that worked is broken";
    };
    "archon-type-feature" = {
      color = "a2eeef";
      description = "Triage: new behavior";
    };
    "archon-type-refactor" = {
      color = "bfd4f2";
      description = "Triage: same behavior, better structure";
    };
    "archon-type-maintenance" = {
      color = "d4c5f9";
      description = "Triage: dependencies, tooling, CI, or upkeep";
    };
    "archon-type-docs" = {
      color = "0075ca";
      description = "Triage: documentation only";
    };
    "archon-type-question" = {
      color = "d876e3";
      description = "Triage: a question for a person";
    };
    "archon-size-s" = {
      color = "c2e0c6";
      description = "Triage: a few files on one surface";
    };
    "archon-size-m" = {
      color = "fef2c0";
      description = "Triage: several files or two surfaces";
    };
    "archon-size-l" = {
      color = "f9d0c4";
      description = "Triage: several packages, schemas, or surfaces";
    };
    "archon-needs-maintainer" = {
      color = "fbca04";
      description = "Intake: an outside item waits for a maintainer to promote it";
    };
    "archon-triage" = {
      color = "5319E7";
      description = "Intake: a request to triage this item; intake removes it when done";
    };
  };
  labelResource = name: lib.replaceStrings [ "-" ] [ "_" ] name;
  # 仓库里已存在的 archon-* label（import 而非重建）。
  # 当前 GitHub 上只有 config-drift / flake-lock，19 个 archon-* 都由本 stack 创建。
  importedLabels = [ ];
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

    github_issue_label = lib.mapAttrs' (
      name: spec:
      lib.nameValuePair (labelResource name) {
        inherit repository;
        inherit name;
        inherit (spec) color description;
      }
    ) packLabels;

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
  ]
  ++ map (name: {
    to = "github_issue_label.${labelResource name}";
    id = "${repository}:${name}";
  }) importedLabels;
}
