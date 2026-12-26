{
  lib,
  config,
  ...
}:
{
  config = {
    modules.works.devops.terraform.terranix.enable = lib.mkIf (
      config.modules.works.devops.terraform.enable
      && config.modules.works.devops.terraform.opentofu.enable
    ) (lib.mkDefault true);
  };
}
