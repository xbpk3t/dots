{ pkgs }:
let
  g = with pkgs; {

    AI = {
      apm = [ apm-bin ];
      opencli = [ opencli ];
    };

    langs = {
      ts = {
        runtime = [
          nodejs
          typescript
        ];
        lint = [
          eslint
          oxlint
        ];
        format = [
          stylelint
          prettier
        ];
        tools = [ tsx ];
      };

      golang = {
        runtime = [ go ];
        lint = [
          golangci-lint
          betteralign
        ];
        format = [ goimports-reviser ];
        # lsp = [
        #   gopls
        #   golangci-lint-langserver
        # ];
        test = [
          go-mockery
          tparse
        ];
        tools = [
          go-swag
          cobra-cli
          go-mod-graph-chart
          gotools
        ];
      };

      python = {
        runtime = [ python313 ];
        lint = [ ruff ];
        # lsp = [ pyright ];
      };

      markdown = {
        lint = [ rumdl ];
        lsp = [ markdown-oxide ];
        tools = [ mq ];
      };

      rust = {
        runtime = [
          rustc
          cargo
        ];
        lint = [ clippy ];
        format = [ rustfmt ];
        # lsp = [ rust-analyzer ];
      };

      lua = {
        runtime = [ luajit ];
        lint = [ luajitPackages.luacheck ];
        format = [ stylua ];
        # lsp = [ lua-language-server ];
        test = [ luajitPackages.busted ];
        tools = [ luajitPackages.luarocks ];
      };

      yaml = {
        lint = [ ryl ];
        # lsp = [ yaml-language-server ];
        tools = [
          yq-go
        ];
      };

      json = {
        tools = [
          jq
          miller
        ];
      };

      toml = {
        format = [ taplo ];
        # lsp = [ tombi ];
      };

      proto = {
        lint = [ api-linter ];
        tools = [
          buf
          protoc-gen-go
          protoc-gen-go-grpc
        ];
      };

      cpp = {
        runtime = [ gcc ];
      };

      # tex = {
      #   lsp = [ texlab ];
      # };

      # zig = {
      #   lsp = [ zls ];
      # };

      nix = {
        format = [ nixfmt ];
        lint = [
          statix
          deadnix
        ];
        # lsp = [
        #   nil
        #   nixd
        # ];
      };

      shell = {
        lint = [ shellcheck ];
        format = [ shfmt ];
        # lsp = [ bash-language-server ];
      };

      nushell = {
        lint = [ nu-lint ];
      };

      langs = {
        lint = [
          typos
          dotenv-linter
        ];
        format = [
          kdlfmt
          treefmt
        ];
      };
    };

    os = {
      shell = {
        interactive = [ gum ];
        urls = [ xurls ];
        replace = [ sd ];
        completion = [
          zsh-completions
          carapace
        ];
        dev-env = [
          devbox
          devenv
        ];
        file-sync = [ rclone ];
        info = [ microfetch ];
        search = [ ripgrep-all ];
      };

      build-tool = {
        go-task = [ go-task ];
        makefile = [ gnumake ];
      };

      network = {
        dns = [
          dig
          dnslookup
        ];
        probe = [
          fping
          gping
          trippy
        ];
        connect = [
          netcat
          websocat
        ];
        capture = [
          tcpdump
          tcpflow
        ];
        ip = [ ipcalc ];
        ssh = [
          sshpass
          trzsz-ssh
          openssh
        ];
        tls = [ openssl ];
        http = [
          curl
          xh
        ];
      };

      container = {
        docker = [
          docker
          docker-credential-helpers
        ];
        image = [
          dive
          docker-slim
        ];
        # lsp = [ dockerfile-language-server ];
        security = [
          hadolint
          trivy
        ];
      };

      system = {
        compress = [
          ouch-rar
          xz
          zstd
        ];
        base = [
          file
          which
        ];
        monitor = [ btop ];
        disk = {
          inspect = [
            smartmontools
            dua
            gdu
            dysk
          ];
          clean = [ bleachbit ];
        };
        process = [ lsof ];
      };

      media = {
        images = [
          ffmpeg-headless
          imagemagick
          libwebp
          exiftool
        ];
      };

      nixos = {
        pack = [
          nvfetcher
          nix-init
          nurl
        ];
        analysis = [ hydra-check ];
        nix-unit = [ nix-unit ];
        secrets = [
          age
          sops
        ];
      };
    };

    works = {
      devops = {
        git = {
          commit = [ cocogitto ];
          worktree = [ worktrunk ];
          security = [ gitleaks ];
          glab = [ glab ];
          gh-extensions = [
            gh-stack
            gh-dash
            gh-f
            gh-poi
          ];
          tui = [
            lazygit
          ];
          cr = [ tuicr ];

          tools = [
            git-filter-repo
            ugit
            gitsnip
            git-quick-stats
          ];
        };

        terraform = {
          runtime = [
            opentofu
            terramate
          ];
          terranix = [ terranix ];
          # lsp = [ terraform-ls ];
        };

        ansible = [
          ansible
          ansible-lint
        ];
      };

      cicd = {
        ci = {
          pre-commit = [
            prek
          ];
          gh-actions = [
            actionlint
            zizmor
          ];
        };
        # cd = {
        #   fluxcd = [
        #     fluxcd
        #     fluxcd-operator
        #   ];
        # };
      };

      test = {
        stress = [
          k6
        ];
      };

      pwn.recon = [
        nmap
        naabu
        # fscan
        # subfinder
        # httpx
        # dnsx
        # gau
      ];

      #   websec = [
      #     katana
      #     nuclei
      #     nuclei-templates
      #     sqlmap
      #   ];
      #
      #   pwn.intranet = [
      #     gophish
      #     mimikatz
      #     python313Packages.impacket
      #     chisel
      #   ];

    };

    infra = {
      cloud-platform = {
        # zsh-completions 也带 Cloud Foundry 的 `_cf`；hiPrio 让 cf 自己的 completion 在 buildEnv 冲突中胜出。
        cf = [ (pkgs.lib.hiPrio cf) ];
        gcp = [ google-cloud-sdk ];
      };

      grpc = {
        tools = [ grpcurl ];
      };

      k8s = {
        kubectl = [
          kubectl
          kubie
          kustomize
          kustomize-sops
        ];
        security = [
          kubernetes-polaris
          conftest
        ];
        helm = [
          helm-dashboard
          kubernetes-helm
          kubernetes-helmPlugins.helm-diff
        ];
        # lsp = [ helm-ls ];
      };
    };

    mw = {
      gateway = {
        caddy = [ caddy ];
      };

      db = {
        sqlite = [
          sqlite
        ];
        duckdb = [ duckdb ];
        migrate = [ go-migrate ];
      };
    };
  };
in
g
