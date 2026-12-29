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
    infra.enable = true;

    os = {
      enable = true;
      system.disk.clean.enable = false;
      shell.dev-env.enable = false;
      herdr-core.enable = false;
      nvim.enable = false;
      ssh-hosts.github.enable = false;
    };

    mw.enable = true;
    works.enable = true;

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
      claude.enable = true;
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
      yaml.lsp.enable = false;
    };

    zzz.enable = true;
    xdg.enable = true;
  };
}
