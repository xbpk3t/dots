{ pkgs }:
let
  g = with pkgs; {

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
        lint = [ yamllint ];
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
          lazyssh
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
        tools = [ ctop ];
        image = [
          dive
          docker-slim
        ];
        # lsp = [ dockerfile-language-server ];
        security = [
          trivy
          syft
          grype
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
        disk = {
          inspect = [
            smartmontools
            dua
            gdu
            dysk
          ];
          clean = [ bleachbit ];
        };
        monitor = [ lazyjournal ];
        process = [
          lsof
          procs
        ];
      };

      media = {
        images = [
          ffmpeg
          imagemagick
          libwebp
          exiftool
        ];
      };

      android = [
        android-tools
        scrcpy
      ];

      nixos = {
        pack = [
          nvfetcher
          nurl
        ];
        analysis = [ hydra-check ];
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
          stats = [ git-quick-stats ];
          glab = [ glab ];
          gh-extensions = [
            gh-stack
            gh-dash
            gh-f
            gh-poi
          ];
          tui = [
            lazygit
            delta
          ];
          cr = [ tuicr ];

          tools = [
            git-filter-repo
            ugit
            gitsnip
          ];
        };

        terraform = {
          opentofu = [ opentofu ];
          terranix = [ terranix ];
          terramate = [ terramate ];
          tools = [
            tflint
            terraform-docs
          ];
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
            python3Packages.pre-commit-hooks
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
      cloud-platform = [ (pkgs.lib.hiPrio cf) ];

      k8s = {
        kubectl = [
          kubectl
          kubectx
          kubie
          kubefwd
          kube-capacity
          kubectl-graph
          kubecm
          kubecfg
          kustomize
          kustomize-sops
          stern
        ];
        cluster = [
          compose2nix
          kompose
          cilium-cli
          kubebuilder
          kubevirt
        ];
        security = [
          kube-linter
          kubernetes-polaris
          conftest
        ];
        helm = [
          helm-dashboard
          kubernetes-helm
          helmfile
          kubernetes-helmPlugins.helm-diff
        ];
        # lsp = [ helm-ls ];
      };
    };

    mw = {
      gateway = {
        caddy = [ caddy ];
        grpc = [ grpcurl ];
      };

      db = {
        tools = [
          sqlite
          sqlite-utils
          duckdb
          csvkit
        ];
        migrate = [ go-migrate ];
      };
    };
  };
in
g
