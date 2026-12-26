{ inputs, mylib, ... }: {
  imports = [
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (inputs.import-tree (mylib.relativeToRoot "home/darwin"))
  ];

  programs.nix-your-shell.enable = true;

  modules = {
    os.stray-bins.enable = true;

    infra = {
      baseline.tools.enable = true;
      k8s = {
        helm.enable = true;
        # lsp.enable = true;
      };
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
      network.tools.enable = true;
      ssh.tools.enable = true;
      nh.enable = true;
      helix.enable = true;
      # Neovim：仅供 herdr-app 的 herdr-nvim / herdr-gitview 使用；Helix 仍是默认编辑器。
      nvim.enable = true;
      yazi.enable = false;
      ssh-hosts = {
        enable = true;
      };
      rex-server.enable = true;
      # sesh：终端会话管理器（multiplexer 层，和 rex 同放 os/shell）；试用期只在 mba 开。
      sesh.enable = true;
      fetch = {
        enable = true;
        driver = "macchina";
        tools.enable = false;
      };
      herdr-app.enable = true;
      docker = {
        cli.enable = true;
      };
      image = {
        tools.enable = true;
        # lsp.enable = true;
      };
      cntr-sec.tools.enable = true;
      colima.enable = true;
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

      ghostty.enable = false;

      zed.enable = true;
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

      dimcode.enable = true;

      opencli.enable = true;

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
    darwin.baseline.enable = true;
  };
}
