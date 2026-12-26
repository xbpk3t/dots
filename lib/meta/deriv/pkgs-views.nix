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
    ++ g.langs.toml.format
    ++ g.langs.lua.format
    ++ g.langs.langs.lint
    ++ g.langs.langs.format
    ++ g.langs.nix.format
    ++ g.langs.nix.lint
    ++ g.langs.nushell.lint
    ++ g.langs.shell.lint
    ++ g.langs.shell.format;

  infraTools = {
    opentofu = g.works.devops.terraform.opentofu ++ g.works.devops.terraform.terranix;
    terramate = g.works.devops.terraform.terramate;
    lint = g.works.devops.terraform.lint;
    ci = g.langs.yaml.tools ++ g.works.cicd.gh-actions.lint ++ g.os.build-tool.go-task;
  };
in
{
  precommit = precommitTools;

  infra = infraTools;

  ci =
    let
      task = g.os.build-tool.go-task ++ g.works.devops.git.security;
      pc = g.os.build-tool.go-task ++ precommitTools;
      infraShell = task ++ infraTools.opentofu ++ infraTools.terramate;
    in
    {
      inherit task pc;
      infra = infraShell;
      check = infraShell ++ g.works.cicd.gh-actions.lint;
    };
}
