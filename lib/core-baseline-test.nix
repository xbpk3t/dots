# nix-unit suite: home/core minimal-baseline allowlist.
#
# home/core is imported by every host as the minimal baseline. Non-baseline
# modules must live under home/base with an opt-in option. This test catches
# accidental additions to core.
#
# Baseline scope: HM bootstrap + interactive shell layer (zsh/fzf/atuin/
# starship/nushell/session/btop/jq) + git core config + platform option modules
# (nh/networking/ssh-hosts/fetch/stray-bins). Tooling lives under home/base.
{ lib }:
let
  root = ../home/core;

  walk =
    rel: path:
    lib.concatLists (
      lib.mapAttrsToList (
        name: type:
        let
          nextRel = if rel == "" then name else "${rel}/${name}";
        in
        if type == "directory" then
          walk nextRel (path + "/${name}")
        else if lib.hasSuffix ".nix" name then
          [ nextRel ]
        else
          [ ]
      ) (builtins.readDir path)
    );

  files = walk "" root;

  allowed = [
    "init.nix"
    "os/atuin.nix"
    "os/fzf.nix"
    "os/networking.nix"
    "os/nh.nix"
    "os/nushell.nix"
    "os/session.nix"
    "os/shell/btop.nix"
    "os/shell/fetch.nix"
    "os/shell/jq.nix"
    "os/shell/ssh.nix"
    "os/starship.nix"
    "os/stray-bins.nix"
    "os/zsh.nix"
    "works/devops/git.nix"
  ];
in
{
  testCoreBaselineAllowlist = {
    expr = lib.filter (f: !(builtins.elem f allowed)) files;
    expected = [ ];
  };
}
