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
        format = [ kdlfmt ];
      };
    };

    os = {
      shell-tools = {
        interactive = [ gum ];
        urls = [ xurls ];
        replace = [ sd ];
      };

      fetch = {
        tools = [ microfetch ];
      };

      direnv = {
        tools = [
          devbox
          devenv
        ];
      };

      ssh = {
        tools = [
          sshpass
          lazyssh
        ];
      };

      android.tools = [
        android-tools
        scrcpy
      ];

      network = {
        tools = [
          fping
          dig
          dnslookup
          gping
          trippy
          lsof
          tcpdump
          trzsz-ssh
          procs
          netcat
          websocat
          tcpflow
          ipcalc
        ];
      };

      zsh = {
        tools = [
          zsh-completions
          carapace
        ];
      };

      taskfile = {
        runner = [ go-task ];
        make = [ gnumake ];
      };

      sys-mon.tools = [ lazyjournal ];

      diagram = {
        tools = [
          mermaid-cli
          plantuml
          pikchr
          d2
        ];
        graph = [ graphviz ];
      };

      images-cli.tools = [
        ffmpeg
        imagemagick
        libwebp
        exiftool
      ];

      http.clients = [
        curl
        xh
      ];

      system = {
        archive = [
          ouch-rar
          xz
          zstd
        ];
        cli = [
          file
          which
        ];
      };

      disk = {
        tools = [
          smartmontools
          dua
          gdu
          dysk
        ];
        clean = [ bleachbit ];
      };

      docker.cli = [
        docker
        docker-credential-helpers
        ctop
      ];
      image = {
        tools = [
          dive
          docker-slim
        ];
        # lsp = [ dockerfile-language-server ];
      };
      cntr-sec.tools = [
        trivy
        syft
        grype
      ];

      nix-tools = {
        packaging = [
          noogle-search
          nvfetcher
          crane
          nurl
        ];
        analysis = [
          nixtract
          hydra-check
          nix-melt
          nix-tree
          nix-converter
        ];
        cli = [
          nix-output-monitor
          nixos-anywhere
          deploy-rs
          cloudflared
        ];
      };
    };

    works = {
      devops = {
        git = {
          extras = [
            git-filter-repo
            ugit
          ];
          commit = [ commitizen ];
          download = [ gitsnip ];
          security = [ gitleaks ];
          stats = [ git-quick-stats ];
          forge = [ glab ];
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
          worktree = [ worktrunk ];
          tuicr = [ tuicr ];
        };

        terraform = {
          opentofu = [ opentofu ];
          terranix = [ terranix ];
          terramate = [ terramate ];
          lint = [
            tflint
            terraform-docs
          ];
          # lsp = [ terraform-ls ];
          ansible = [
            ansible
            ansible-lint
          ];
        };
      };

      cicd = {
        pre-commit = {
          runner = [
            prek
            python3Packages.pre-commit-hooks
          ];
          formatter = [ treefmt ];
        };
        gh-actions.lint = [
          actionlint
          zizmor
        ];
        fluxcd.tools = [
          fluxcd
          fluxcd-operator
        ];
        code-quality.tools = [ lychee ];
      };

      test.stress = [
        k6
        vegeta
      ];
      e2e.tools = [ playwright ];

      pwn.recon = [
        nmap
        naabu
        fscan
        subfinder
        httpx
        dnsx
        gau
      ];

      websec.tools = [
        katana
        nuclei
        nuclei-templates
        sqlmap
      ];

      pwn.penetration = [
        gophish
        mimikatz
        python313Packages.impacket
        chisel
      ];

    };

    infra = {
      baseline = {
        tools = [
          openssh
          openssl
          age
          sops
        ];
      };

      cloud-platform = {
        cloudflare = [ (pkgs.lib.hiPrio cf) ];
        rclone = [ rclone ];
      };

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
          stern
        ];
        cluster = [
          compose2nix
          kompose
          kube-linter
          kubernetes-polaris
          conftest
          cilium-cli
          kubebuilder
          kubevirt
          kustomize-sops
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
