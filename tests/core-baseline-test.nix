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
    "base/init.nix"
    "base/os/fzf.nix"
    "base/os/nh.nix"
    "base/os/shell/btop.nix"
    "base/works/devops/git.nix"
    "os/atuin.nix"
    "os/nushell.nix"
    "os/session.nix"
    "os/shell/fetch.nix"
    "os/shell/jq.nix"
    "os/shell/ssh.nix"
    "os/starship.nix"
    "os/stray-bins.nix"
    "os/zsh.nix"
  ];
in
{
  testCoreBaselineAllowlist = {
    expr = lib.filter (f: !(builtins.elem f allowed)) files;
    expected = [ ];
  };
}
