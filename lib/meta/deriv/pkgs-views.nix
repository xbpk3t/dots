# Flatten views over lib/meta/facts/pkgs.nix slices.
#
# 派生层：只聚合 facts，不新增包归属。加/换 linter 改 facts/pkgs.nix 的叶子，
# 这里只在需要新的消费口径时才动。消费者经 lib/default.nix 的
# precommitTools / infraTools 取用。
{ pkgs }:
let
  g = import ../facts/pkgs.nix { inherit pkgs; };

  # CI devShell（outputs/default.nix 的 devShells.default）+ 本地 pre-commit 工具集。
  precommitTools =
    g.works.cicd.pre-commit.runner
    ++ g.works.cicd.pre-commit.formatter
    ++ g.works.cicd.gh-actions.lint
    ++ g.works.devops.git.commit
    ++ g.works.devops.git.security
    ++ g.works.devops.terraform.opentofu
    ++ g.works.devops.terraform.terramate
    ++ g.mw.gateway.caddy
    ++ g.langs.ts.format
    ++ g.langs.python.lint
    ++ g.langs.markdown.lint
    ++ g.langs.yaml.lint
    ++ g.langs.yaml.format
    ++ g.langs.lua.format
    ++ g.langs.langs.lint
    ++ g.langs.langs.format
    ++ g.os.nix-tools.format
    ++ g.os.nix-tools.lint
    ++ g.os.nix-tools.deadnix
    ++ g.os.zsh.lint
    ++ g.os.shell-tools.lint
    ++ g.os.shell-tools.format;

  # devShells.infra + home/base/works/devops/tf.nix 共用。
  infraTools = {
    opentofu = g.works.devops.terraform.opentofu ++ g.works.devops.terraform.terranix;
    terramate = g.works.devops.terraform.terramate;
    lint = g.works.devops.terraform.lint;
    # 只进 devShell / CI、不装进 home profile 的工具（CI 用 `nix develop .#infra --command task ...`）。
    ci = g.langs.yaml.json ++ g.works.cicd.gh-actions.lint ++ g.os.taskfile.runner;
  };
in
{
  precommit = precommitTools;

  infra = infraTools;

  # CI devShells（outputs/default.nix 的 devShells.ci-*）：按能力拆最小工具集。
  # nushell 由 HM programs.nushell 管理、不在 facts；ci-pc / ci-size 在 outputs/default.nix 单独补。
  ci =
    let
      # CI task 壳带 gitleaks：gitleaks-history 等直接调 gitleaks 的 job 用；
      # prek 只在跑 `task pc` 的 job（ci-pc）需要。
      task = g.os.taskfile.runner ++ g.works.devops.git.security;
      # pre-commit job 跑 prek --all-files，需要 devShell.default 的完整 hook 工具集。
      pc = g.os.taskfile.runner ++ precommitTools;
      infraShell = task ++ infraTools.opentofu ++ infraTools.terramate;
    in
    {
      inherit task pc;
      infra = infraShell;
      check = infraShell ++ g.works.cicd.gh-actions.lint;
    };
}
