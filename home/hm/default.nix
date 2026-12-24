{
  hostMeta,
  lib,
  mylib,
  ...
}:
{
  imports = [
    (mylib.relativeToRoot "home/base/os/shell/herdr-core.nix")

    (mylib.relativeToRoot "home/hm/nezha.nix")

    (mylib.relativeToRoot "home/core/init.nix")
    (mylib.relativeToRoot "home/core/os/session.nix")
    (mylib.relativeToRoot "home/core/os/atuin.nix")
    (mylib.relativeToRoot "home/core/os/fzf.nix")
    (mylib.relativeToRoot "home/core/os/nushell.nix")
    (mylib.relativeToRoot "home/core/os/starship.nix")
    (mylib.relativeToRoot "home/core/os/stray-bins.nix")
    (mylib.relativeToRoot "home/core/os/zsh.nix")
    (mylib.relativeToRoot "home/core/os/shell/btop.nix")
    (mylib.relativeToRoot "home/core/os/shell/fetch.nix")
    (mylib.relativeToRoot "home/core/os/shell/jq.nix")
    (mylib.relativeToRoot "home/core/works/devops/git.nix")
    (mylib.relativeToRoot "home/core/os/shell/ssh.nix")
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
