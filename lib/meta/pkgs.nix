# Package inventory mirroring docs `data/gh` shelves -> topics -> capability slices.
#
# This file is the single source of truth for package ownership. Each package
# belongs to exactly one leaf slice; consumers compose slices instead of
# re-declaring package names. `views` holds the flatten views (CI pre-commit,
# infra devShell) built from those slices; the guard in lib/meta/pkgs-test.nix
# enforces that no package appears in two leaves.
#
# Structure: shelf (data/gh directory) -> topic (normalized lowercase) -> slice.
# Slices are capability slices, not data/gh kinds.
#
# Scope: shared/capability package sets consumed by home modules and lib views.
# Packages managed by HM program modules (programs.git / programs.jq /
# programs.delta), flake inputs, overrides, or platform conditionals stay in
# their module files and are intentionally absent from this inventory.
{ pkgs }:
let
  g = with pkgs; {

    langs = {
      ts = {
        runtime = [ nodejs ];
        compiler = [ typescript ];
        runtimeExtra = [ tsx ];
        lint = [
          eslint
          oxlint
        ];
        format = [
          stylelint
          prettier
        ];
        deps = [
          npm-check
          npm-check-updates
        ];
        lsp = [ typescript-language-server ];
      };

      golang = {
        runtime = [ go ];
        lint = [ golangci-lint ];
        quality = [
          golangci-lint-langserver
          goimports-reviser
          betteralign
        ];
        codegen = [
          protoc-gen-go
          go-mockery
          templ
          goctl
        ];
        release = [
          go-migrate
          go-mod-graph-chart
        ];
        test = [ tparse ];
        gotools = [ gotools ];
        scaffolding = [
          go-swag
          cobra-cli
        ];
        lsp = [ gopls ];
      };

      python = {
        runtime = [ python313 ];
        lint = [ ruff ];
        lsp = [ pyright ];
      };

      markdown = {
        lint = [ rumdl ];
        tools = [ mdq ];
        lsp = [ markdown-oxide ];
      };

      rust = {
        runtime = [
          rustc
          cargo
          rustfmt
          clippy
        ];
        lsp = [ rust-analyzer ];
      };

      lua = {
        runtime = [ lua ];
        format = [ stylua ];
        lsp = [ lua-language-server ];
      };

      yaml = {
        lint = [ yamllint ];
        lsp = [ yaml-language-server ];
        format = [ taplo ];
        json = [ jq ];
        cli = [ yq-go ];
      };

      cpp = {
        runtime = [
          gcc
          cmake
        ];
        lsp = [ clang-tools ];
      };

      bash.lsp = [ bash-language-server ];
      tex.lsp = [ texlab ];
      zig.lsp = [ zls ];

      # data/gh: langs/langs.yml -> topic: langs
      langs = {
        lint = [ typos ];
        format = [ kdlfmt ];
        cli = [ miller ];
        api = [ api-linter ];
        general = [
          cookiecutter
          dotenv-linter
        ];
      };
    };

    os = {
      # data/gh: os/shell.yml
      shell-tools = {
        lint = [ shellcheck ];
        format = [ shfmt ];
        interactive = [ gum ];
        urls = [ xurls ];
      };

      zsh = {
        tools = [
          zsh-completions
          carapace
        ];
        lint = [ nu-lint ];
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

      # data/gh: os/HTTP.yml -> topic: HTTP
      http.clients = [
        curl
        xh
        httpie
        httpyac
      ];

      # data/gh: os/system.yml -> topics: disk / system
      system = {
        archive = [
          ouch-rar
          xz
          zstd
        ];
        disk = [
          dua
          gdu
          dysk
        ];
        cli = [
          file
          which
        ];
      };

      disk = {
        tools = [ smartmontools ];
        clean = [ bleachbit ];
        linux = [ nvme-cli ];
      };

      # data/gh: os/docker.yml -> topics: docker / image / cntr-sec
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
        lsp = [ dockerfile-language-server ];
      };
      cntr-sec.tools = [
        trivy
        syft
        grype
      ];

      # data/gh: os/nixos.yml -> topic: nix-tools
      nix-tools = {
        format = [ nixfmt ];
        lint = [ statix ];
        deadnix = [ deadnix ];
        lsp = [
          nil
          nixd
        ];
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
      # data/gh: works/DevOps.yml -> topic: git
      devops = {
        git = {
          extras = [
            git-extras
            git-filter-repo
            ugit
          ];
          commit = [ commitizen ];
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
        };

        # data/gh: works/DevOps.yml -> topic: terraform / ansible
        terraform = {
          opentofu = [ opentofu ];
          terranix = [ terranix ];
          terramate = [ terramate ];
          lint = [
            tflint
            terraform-docs
          ];
          lsp = [ terraform-ls ];
          ansible = [
            ansible
            ansible-lint
          ];
        };
      };

      # data/gh: works/CICD.yml
      cicd = {
        pre-commit = {
          runner = [
            prek
            python3Packages.pre-commit-hooks
          ];
          formatter = [ treefmt ];
        };
        gh-actions.lint = [ actionlint ];
        cd.tools = [
          fluxcd
          fluxcd-operator
        ];
        goreleaser.tools = [ goreleaser ];
        code-quality.tools = [ lychee ];
      };

      # data/gh: works/test.yml -> topic: stress-test
      test.stress = [
        k6
        vegeta
      ];
      # data/gh: works/E2E.yml -> topic: playwright
      e2e.tools = [ playwright ];

      # data/gh: works/pwn.yml -> topic: recon
      pwn.recon = [
        nmap
        naabu
        fscan
        subfinder
        httpx
        dnsx
        gau
      ];

      # data/gh: works/websec.yml -> topic: websec
      websec.tools = [
        katana
        nuclei
        nuclei-templates
        sqlmap
      ];

      # data/gh: works/pwn.yml -> topic: penetration
      pwn.penetration = [
        gophish
        mimikatz
        python313Packages.impacket
        chisel
      ];
    };

    infra = {
      # data/gh: infra/cloud-platform.yml
      cloud-platform = {
        cloudflare = [ cf ];
      };

      # data/gh: infra/k8s.yml -> topics: kubectl / helm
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
        lsp = [ helm-ls ];
      };
    };

    mw = {
      # data/gh: mw/gateway.yml -> topic: gateway
      gateway = {
        caddy = [ caddy ];
        grpc = [
          grpcurl
          buf
          protoc-gen-go-grpc
        ];
      };

      # data/gh: mw/db.yml -> topic: db
      db.tools = [
        sqlite
        sqlite-utils
        duckdb
        csvkit
      ];
    };
  };
in
g
// {
  # Flatten views over the slices above. Callers use these via lib/default.nix;
  # leaf slices themselves stay single-purpose so ownership stays unambiguous.
  views = {
    precommit =
      g.works.cicd.pre-commit.runner
      ++ g.works.cicd.pre-commit.formatter
      ++ g.works.cicd.gh-actions.lint
      ++ g.works.devops.git.commit
      ++ g.works.devops.git.security
      ++ g.works.devops.terraform.opentofu
      ++ g.works.devops.terraform.terramate
      ++ g.mw.gateway.caddy
      ++ g.langs.ts.format
      ++ g.langs.python.lint
      ++ g.langs.markdown.lint
      ++ g.langs.yaml.lint
      ++ g.langs.yaml.format
      ++ g.langs.lua.format
      ++ g.langs.langs.lint
      ++ g.langs.langs.format
      ++ g.os.nix-tools.format
      ++ g.os.nix-tools.lint
      ++ g.os.nix-tools.deadnix
      ++ g.os.zsh.lint
      ++ g.os.shell-tools.lint
      ++ g.os.shell-tools.format;

    infra = {
      opentofu = g.works.devops.terraform.opentofu ++ g.works.devops.terraform.terranix;
      terramate = g.works.devops.terraform.terramate;
      lint = g.works.devops.terraform.lint;
      # 只进 devShell / CI、不装进 home profile 的工具。
      ci = g.langs.yaml.json ++ g.works.cicd.gh-actions.lint ++ g.os.taskfile.runner;
    };
  };
}
