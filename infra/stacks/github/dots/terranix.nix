# terranix: xbpk3t/dots 的 main ruleset、Actions secrets/variables。
#
# 生成：
#   task tf:terranix
# 回退：git revert 会恢复同目录被删除的 HCL 文件。
#
# ruleset 与 .github/workflows 强耦合：required check 名称改了但这里没跟着改，
# 保护会静默失效。bypass actor 用 RepositoryRole admin 而不是某个具体用户：
# provider 文档不支持 User 类型，个人仓库 admin 只有本人，语义等价。
#
# Actions secrets 的值不写在这里：plan/apply 时由 Taskfile 把本地 sops-nix 环境变量
# （CI 里是 repo secrets）映射为 TF_VAR_*，generated.tf.json 只含 var 引用。
# 注意 provider 会把 secret 明文存进 R2 state。
{ lib, ... }:
let
  facts = import ../../../facts.nix;
  infraLib = import ../../../terranix-lib.nix;

  repository = "dots";

  # 与 infra/taskfile/Taskfile.stack.yml 的 TF_VAR_* 映射配套。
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
          actor_id = 5; # RepositoryRole: admin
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
