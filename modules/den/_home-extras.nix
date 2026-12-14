# Home Manager modules every HM environment gets: host-nested users
# (modules/den/users.nix) and standalone homes (modules/den/instantiate.nix).
{ inputs }: [
  inputs.nix-index-database.homeModules.default
  inputs.sops-nix.homeManagerModules.sops
]
