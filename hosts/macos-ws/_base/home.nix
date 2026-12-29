{
  inputs,
  mylib,
  ...
}:
{
  imports = [
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (inputs.import-tree (mylib.relativeToRoot "home/darwin"))
  ];

  programs.nix-your-shell.enable = true;

  modules = {
    infra.enable = true;
    mw.enable = true;
    zzz.enable = true;
    darwin.baseline.enable = true;

    os = {
      enable = true;
      system.disk.clean.enable = false;
      shell.dev-env.enable = false;
      herdr-core.enable = false;
      yazi.enable = false;
      ssh-hosts.github.enable = false;
    };

    works = {
      enable = true;
      crawler.enable = false;
    };

    desktop = {
      stylix.enable = true;
      zed.enable = true;
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      claude.enable = true;
      pi.enable = true;

      dagu = {
        enable = true;
        role = "worker";
      };
      archon = {
        cli.enable = true;
        wake.enable = true;
      };

      skills.enable = true;
      deja.enable = true;
    };

    langs = {
      enable = true;
      rust.enable = false;
      proto.lint.enable = false;
    };
  };
}
