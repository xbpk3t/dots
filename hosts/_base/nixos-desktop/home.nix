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
      baseline.tools.enable = true;
      k8s.enable = true;
      cloud-platform.enable = true;
      tailscale-token.enable = true;
    };

    os = {
      nix-tools = {
        packaging.enable = true;
        analysis.enable = true;
      };
      system.enable = true;
      http.clients.enable = true;
      shell-tools = {
        interactive.enable = true;
        urls.enable = true;
      };
      images-cli.tools.enable = true;
      diagram.graph.enable = true;
      disk = {
        tools.enable = true;
        clean.enable = false;
      };
      gpg.enable = true;
      linux-pkgs.enable = true;
      network.tools.enable = true;
      ssh.tools.enable = true;
      nh.enable = true;
      helix.enable = true;
      yazi.enable = true;
      ssh-hosts.enable = true;
      rex-server.enable = true;
      fetch = {
        enable = true;
        driver = "macchina";
        tools.enable = false;
      };
      herdr-app.enable = true;
      sys-mon.tools.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw = {
      db.tools.enable = true;
      db.migrate.enable = true;
      gateway.enable = true;
    };

    devops.hunk.enable = false;

    works = {
      crawler.enable = true;
      pwn.recon.enable = true;
      test.stress.enable = true;
      e2e.tools.enable = true;
      cicd.enable = true;
      devops = {
        git.enable = true;
        terraform.enable = true;
      };
    };

    desktop = {
      stylix.enable = true;
      gnome.enable = true;
      vicinae.enable = true;
      media.mpv.enable = true;
      chromium.enable = true;
      zed.enable = false;
      ghostty.enable = false;
      firefox.enable = false;
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      codex.enable = false;
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      pi.enable = true;
      dsh.enable = false;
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
      cpp.enable = true;
      golang.enable = true;
      json.tools.enable = true;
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
        lint.enable = true;
        tools.enable = true;
      };
      python.enable = true;
      rust = {
        enable = false;
        # lsp.enable = true;
      };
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
