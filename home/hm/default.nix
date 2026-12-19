{
  config,
  hostMeta,
  lib,
  mylib,
  ...
}:
{
  imports = [
    # herdr-core config only. The package/wrappers stay on the first-contact
    # bootstrap path: ~/.nix-profile/bin/hc would shadow the socket-aware
    # wrappers in ~/.local/bin and break herdr-app's socket selection.
    (mylib.relativeToRoot "home/base/os/shell/herdr-core.nix")

    # Nezha is a user service; there is no system-unit fallback.
    (mylib.relativeToRoot "home/hm/nezha.nix")

    # home/core: 最小基线（curated for vendor PAs）。非基线能力已迁到
    # home/base 并在下方按 opt-in 组显式 import；不再放 mw/cntr/taskfile 等。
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
    (mylib.relativeToRoot "home/base/works/devops/gh-dash.nix")
    (mylib.relativeToRoot "home/base/os/journalctl.nix")
    (mylib.relativeToRoot "home/base/works/devops/lazygit.nix")
    (mylib.relativeToRoot "home/base/works/devops/worktrunk.nix")
    (mylib.relativeToRoot "home/base/works/devops/git-extras.nix")
    (mylib.relativeToRoot "home/base/works/devops/gitlab.nix")
  ];

  # Platform user is a fleet fact (meta.nix ssh.user); do not duplicate it
  # in every host's home.nix. home/core/init.nix derives homeDirectory from it.
  home = {
    # 平台用户是 root；define-user 的默认 home.username 会让位给这个覆盖。
    username = lib.mkForce hostMeta.ssh.user;

    # first-contact writes ~/.local/bin wrappers; HM owns PATH so no shell rc
    # append is needed.
    sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];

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

    # Tailnet SSH entries only; GitHub identity/key stays off (option default).
    ssh-hosts.enable = true;
  };
}
