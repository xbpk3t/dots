{
  inputs,
  mylib,
  ...
}:
{
  imports = [
    ../../../_base/nixos-wsl
    inputs.sops-nix.nixosModules.sops
    (mylib.relativeToRoot "secrets/default.nix")
  ];

  modules.wsl.graphics.enable = true;
}
