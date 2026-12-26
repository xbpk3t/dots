{
  hostMeta,
  inputs,
  lib,
  mylib,
  ...
}:
{
  imports = [
    (mylib.relativeToRoot "home/base/os/shell/herdr-core.nix")

    (mylib.relativeToRoot "home/hm/nezha.nix")

    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "home/base/works/devops/gh.nix")
    (mylib.relativeToRoot "home/base/os/journalctl.nix")
    (mylib.relativeToRoot "home/base/works/devops/lazygit.nix")
    (mylib.relativeToRoot "home/base/works/devops/worktrunk.nix")
    (mylib.relativeToRoot "home/base/works/devops/gitlab.nix")
  ];

  home = {
    username = lib.mkForce hostMeta.ssh.user;

    # Fresh vendor PAs often ship a platform .bashrc/.profile. Back them up
    # instead of failing the first activation with "would be clobbered".
    backupFileExtension = "backup";
  };

  modules.os = {
    herdr-core = {
      enable = true;
      installPackage = false;
      settings.restore_screen = true;
    };

    ssh-hosts.enable = true;
  };
}
