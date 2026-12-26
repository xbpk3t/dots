{
  inputs,
  mylib,
  ...
}:
{
  imports = [
    ../../_base
    inputs.sops-nix.nixosModules.sops
    (mylib.relativeToRoot "secrets/default.nix")
  ];

  modules.wsl.graphics.enable = true;
}
