{ inputs, mylib, ... }:
{
  imports = [
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/nixos"))
  ];

  programs.nix-your-shell.enable = true;

  modules = {
    os.stray-bins.enable = true;

    infra = {
      enable = true;
      cloud-platform.tailscale-token.enable = true;
    };

    os = {
      enable = true;
      nixos.nix-unit.enable = true;
      system.disk.clean.enable = false;
      shell.dev-env.enable = false;
      gpg.enable = true;
      linux-pkgs.enable = true;
      nh.enable = true;
      helix.enable = true;
      yazi.enable = true;
      ssh-hosts.enable = true;
      herdr-app.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw.enable = true;

    works = {
      enable = true;
      crawler.enable = true;
    };

    desktop = {
      stylix.enable = true;
      gnome.enable = true;
      vicinae.enable = true;
      media.mpv.enable = true;
      chromium.enable = true;
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      pi.enable = true;
      archon = {
        cli.enable = true;
        wake.enable = true;
      };
      skills.enable = true;
      deja.enable = true;
      mcp.isDesktop = true;
    };

    langs = {
      enable = true;
      rust.enable = false;
      proto.lint.enable = false;
      pnpm.enable = true;
      pandoc.enable = true;
    };

    zzz.enable = true;
    xdg.enable = true;
  };
}
