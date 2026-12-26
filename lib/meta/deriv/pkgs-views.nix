{ pkgs }:
let
  g = import ../facts/pkgs.nix { inherit pkgs; };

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

  infraTools = {
    opentofu = g.works.devops.terraform.opentofu ++ g.works.devops.terraform.terranix;
    terramate = g.works.devops.terraform.terramate;
    lint = g.works.devops.terraform.lint;
    ci = g.langs.yaml.tools ++ g.works.cicd.gh-actions.lint ++ g.os.taskfile.runner;
  };
in
{
  precommit = precommitTools;

  infra = infraTools;

  ci =
    let
      task = g.os.taskfile.runner ++ g.works.devops.git.security;
      pc = g.os.taskfile.runner ++ precommitTools;
      infraShell = task ++ infraTools.opentofu ++ infraTools.terramate;
    in
    {
      inherit task pc;
      infra = infraShell;
      check = infraShell ++ g.works.cicd.gh-actions.lint;
    };
}
