# terranix: xbpk3t/dots 的 main ruleset。
#
# 生成：
#   task tf:terranix
# 回退：git revert 会恢复同目录被删除的 HCL 文件。
#
# ruleset 与 .github/workflows 强耦合：required check 名称改了但这里没跟着改，
# 保护会静默失效。bypass actor 用 RepositoryRole admin 而不是某个具体用户：
# provider 文档不支持 User 类型，个人仓库 admin 只有本人，语义等价。
_:
let
  facts = import ../../../../facts.nix;
  infraLib = import ../../../../terranix-lib.nix;

  repository = "dots";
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

  resource.github_repository_ruleset.main = {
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

  import = [
    {
      to = "github_repository_ruleset.main";
      id = "${repository}:20791042";
    }
  ];
}
