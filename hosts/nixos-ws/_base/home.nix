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
      k8s.enable = true;
      cloud-platform = {
        enable = true;
        tailscale-token.enable = true;
      };
    };

    os = {
      nixos = {
        pack.enable = true;
        analysis.enable = true;
        nix-unit.enable = true;
        secrets.enable = true;
      };
      system = {
        enable = true;
        disk.clean.enable = false;
      };
      shell = {
        interactive.enable = true;
        urls.enable = true;
        dev-env.enable = false;
        replace.enable = true;
        file-sync.enable = true;
      };
      media.images.enable = true;
      gpg.enable = true;
      linux-pkgs.enable = true;
      network.enable = true;
      nh.enable = true;
      helix.enable = true;
      yazi.enable = true;
      ssh-hosts.enable = true;
      rex-server.enable = true;
      fetch = {
        enable = true;
        driver = "macchina";
      };
      herdr-app.enable = true;
      build-tool.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw = {
      db = {
        sqlite.enable = true;
        duckdb.enable = true;
        migrate.enable = true;
      };
      gateway.enable = true;
    };

    works = {
      crawler.enable = true;
      pwn.recon.enable = true;
      test.enable = true;
      cicd.enable = true;
      devops = {
        git.enable = true;
        terraform.enable = true;
        ansible.enable = true;
      };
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
      dagu = {
        enable = true;
        schedulerPort = 0;
      };
      archon = {
        cli.enable = true;
        wake.enable = true;
      };
      skills.enable = true;
      deja.enable = true;
      mcp.isDesktop = true;
    };

    langs = {
      pnpm.enable = true;
      cpp.enable = true;
      golang.enable = true;
      json.tools.enable = true;
      langs.format.enable = true;
      langs.lint.enable = true;
      lua = {
        runtime.enable = true;
        lint.enable = true;
        # lsp.enable = true;
        test.enable = true;
        tools.enable = true;
      };
      markdown.enable = true;
      nix = {
        format.enable = true;
        lint.enable = true;
        # lsp.enable = true;
      };
      pandoc.enable = true;
      proto = {
        lint.enable = false;
        tools.enable = true;
      };
      python.enable = true;
      shell = {
        lint.enable = true;
        format.enable = true;
        # lsp.enable = true;
      };
      # tex.lsp.enable = true;
      ts.enable = true;
      # yaml.lsp.enable = true;
      # zig.lsp.enable = true;
    };

    zzz.enable = true;
    xdg.enable = true;
  };
}
