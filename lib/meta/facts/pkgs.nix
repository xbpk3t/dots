# Package inventory mirroring docs `data/gh` shelves -> topics -> capability slices.
#
# This file is the single source of truth for package ownership. Each package
# belongs to exactly one leaf slice; consumers compose slices instead of
# re-declaring package names. Flatten views (CI pre-commit, infra devShell)
# live in lib/meta/deriv/pkgs-views.nix; the guard in lib/meta/tests/pkgs-test.nix
# enforces that no package appears in two leaves.
#
# 纯数据：叶子必须是 list，不在这里做跨 slice 聚合。
#
# Structure: shelf (data/gh directory) -> topic (normalized lowercase) -> slice.
# Slices are capability slices, not data/gh kinds.
#
# Scope: 静态 nixpkgs 包的归属（capability slice），也是 home/pkgs.nix 的生成源：
# 每个 leaf 对应生成的 modules.<path>.enable 开关，启用后由 home/pkgs.nix 统一装进
# home.packages；config-bearing module 直接读取 leaf 开关来门控自己的非包配置。
# 下列内容刻意留在各自 module，不在本 facts 中：
#   - programs.* 管理的程序与配置（programs.git / programs.jq / programs.delta /
#     programs.go / programs.bun / programs.uv / programs.direnv 等）
#   - flake inputs（llm-agents / nix-unit 等）
#   - 本地 overlay / wrapper（apm-bin / opencli / dagu / dimcode / gh wrappers 等）
#   - 依赖配置或平台的 computed 包（gcloud components、lsp.packages、zed lspPackages）
#   - platform-attr-risky 或跨层重复的包（vicinae gnome extension、duti、mole-cleaner、
#     bpftools、android/scrcpy、Linux-only 网络列表、darwin 字体、nezha、hello fixture 等）
#   - 已存在 facts slice 但与 programs.* 同源的包（jq / lazygit / delta / go 等）保持
#     现状，不重复新增 slice。
{ pkgs }:
let
  g = with pkgs; {

    # 分组开关（原 home/base/langs 各模块注释）：默认按 leaf 显式开关，host 按组裁剪；
    # 旧模块的 group enable 已拆成下列 capability leaves。
    # 原 baseline.nix：
    #   分组开关：默认全开，保持其他 host 的现状；小配额 host 可按组裁剪。
    # 原 golang.nix：
    #   分组开关：默认全开，保持其他 host 的现状；小配额 host（如 hm PA）按组裁剪。
    # 原 ts.nix：
    #   分组开关：默认全开，保持其他 host 的现状；小配额 host（如 hm PA）按组裁剪。
    langs = {
      ts = {
        # 分类1：额外运行时/执行器（tsx；bun 由 programs.bun 管理，不在 facts）
        runtime = [ nodejs ];
        compiler = [ typescript ];
        runtimeExtra = [ tsx ];
        # 分类2：代码质量（lint + format）
        lint = [
          eslint
          oxlint
        ];
        format = [
          stylelint
          prettier
        ];
        # 分类3：依赖治理
        deps = [
          npm-check
          npm-check-updates
        ];
        lsp = [ typescript-language-server ];
      };

      golang = {
        # statix: 重复的 `options` 键会被报 repeated_keys，旧模块把它收成一个 attrset；
        # 分类1：代码质量与静态分析
        runtime = [ go ];
        lint = [ golangci-lint ];
        quality = [
          golangci-lint-langserver
          goimports-reviser
          betteralign
        ];
        # 分类2：代码生成与工程脚手架（原 go basePackages：go-swag + cobra-cli）
        codegen = [
          protoc-gen-go
          go-mockery
          templ
          goctl
        ];
        # 分类3：发布、迁移与依赖分析
        release = [
          go-migrate
          go-mod-graph-chart
        ];
        # 分类4：测试输出
        test = [ tparse ];
        gotools = [ gotools ];
        # 原 home/base/sys 的 modules.sys.basePackages：只装 go-swag + cobra-cli，
        # 跟 sys 无关，是 Go 的 API/CLI 脚手架，所以并入本模块。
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
        # https://x.com/vikingmute/status/2004471362841403485  speed up rust build on macos. Add APP in "Developer Tools".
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

      # 原 home/base/langs/typst.nix 空占位文件（已删除）的注释：
      # typst moved to home/base/works/devops/typst.nix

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
      # 原 home/base/os/baseline.nix 的边界说明（防 bias）：
      # OS baseline: 让单机作为 Unix 正常工作所需的用户态工具（系统面向，不是 shell）。
      # 边界（防 bias）：
      #   - 要用来维护这台机器（磁盘/压缩/gpg/ssh/网络诊断）→ 本层
      #   - 只在交互式 shell 里用（bat/eza/fd/rg/zoxide）→ home/core/os
      #   - 跨机服务（tailscale/mihomo/nezha）→ modules/nixos/infra
      #
      # 原 home/base/os/shell/diagram.nix：
      # ⚠️ Diagram 工具整体较重：mermaid-cli ~328M（多版本 chromium）、plantuml ~387M（JDK）。
      # 不常用可关；各工具可独立 gating，这里保持整组开关。
      #
      # data/gh: os/shell.yml
      shell-tools = {
        lint = [ shellcheck ];
        format = [ shfmt ];
        interactive = [ gum ];
        urls = [ xurls ];
        # sd：跨平台的 sed 替代（Rust）；replace() zsh 函数与设计取舍见
        # home/base/os/shell/sd.nix 文件头（该模块 mkDefault true，跟随其 import scope）。
        replace = [ sd ];
      };

      # 原 home/core/os/shell/fetch.nix：microfetch 按 driver 选择安装；
      # macchina 由 programs.macchina 管理。
      fetch = {
        microfetch = [ microfetch ];
      };

      # 原 home/base/os/shell/direnv.nix：direnv / nix-direnv 由 programs.direnv 管理；
      # 这里只放额外 shell 环境工具。
      direnv = {
        tools = [
          devbox
          devenv
        ];
      };

      # 原 home/base/os/ssh.nix：
      # 用 lazyssh 替代了 sshs；
      # 文件传输工具 [2026-04-16] 移除 termscp，两点原因：1、我的核心需求是临时上传、下载文件。
      # 基于此需求 trzsz 要比 termscp 更好用。2、termscp安装时需要build，并且很慢。
      # trzsz 具体用法：
      # 1、用 tssh --install-trzsz user@your-vps 在目标VPS上安装 trzsz（默认装到
      #    ~/.local/bin/，在NixOS下没有相应的更nix的方案，所以暂时这么处理也可）
      # 2、直接用ssh登录（推荐用tssh登录，兼容性更好，但是ssh也没啥问题）。trz 上传， tsz 下载。
      # trzsz-ssh moved to home/base/os/network.nix（对应下面的 os.network.tools）。
      ssh = {
        tools = [
          sshpass
          # 用 lazyssh 替代了 sshs
          lazyssh
        ];
      };

      # 原 home/base/os/network.nix（https://github.com/nicolaka/netshoot 参考该repo提供的一些）：
      # 跨平台网络工具；Linux-only 列表因 platform-attr 风险留在
      # home/base/os/network.nix（作为 exception，随 os.network.tools 启用时按 isLinux 安装）。
      network = {
        tools = [
          # 网络工具 (excluding wget/curl which are in minimal)
          fping
          dig
          dnslookup
          # ping, but with a graph(TUI)
          gping
          # 同时支持 linux, darwin, windows
          trippy
          # 查看进程打开的文件
          lsof
          # 网络抓包与 TLS 调试 — 从 home/core/infra/networking.nix 迁入
          tcpdump
          # SSH 文件传输 — 从 home/base/works/devops/ssh.nix 迁入
          trzsz-ssh
          # 进程信息查看（比 ps 更友好）
          procs
          # 类似 nc -zv dokploy-postgres 5432 这种命令
          #
          # 想要最“现代/通用”的功能集合（尤其是 TLS） → 选 netcat（LibreSSL 实现）：它直接把
          # TLS 当一等公民（-c 开 TLS + 一堆证书/校验选项）。
          # - 重点：带 TLS 支持（可直接用参数启用 TLS/证书相关选项），更适合测试 HTTPS/mTLS 之类场景
          # - 同时保留常见的 TCP/UDP 连接、监听、端口探测等基础 netcat 能力
          # - 如果你希望 “一个工具既能测明文端口也能测 TLS”，优先选它
          netcat
          websocat
          tcpflow
          # iperf3
          ipcalc
        ];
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
      # 原 home/base/works/devops/quality.nix 的 ownership 边界：
      # Repo-level quality toolchain (home side).
      #
      # pre-commit runner + 链接/URL 检查。语言 linter/formatter 由各自 capability
      # group 安装（ts/golang/python/markdown、treefmt、cicd、git-extras、tf、
      # gateway、nix-tools/nh 等），避免 quality 变成吞掉其他组的 mega-group。
      #
      # data/gh: works/DevOps.yml -> topic: git
      devops = {
        git = {
          extras = [
            # git-extras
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
          # PR 式评审 agent 产出的 diff（Rust TUI，单静态二进制）；
          # 与 git.tui 分开是因为 tuicr 可独立启用（配置见 devops/tuicr.nix）。
          tuicr = [ tuicr ];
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

      # 原 home/base/works/devops/diagram.nix：重型 diagram 套件在 modules.os.diagram；
      # 这里只装 graphviz（os.diagram.graph leaf）。
      # 原 home/base/works/devops/git-extras.nix 的 delta pager 注释已随 programs.delta
      # 配置迁到 home/base/works/devops/lazygit.nix。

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
      # ⚠️ 安全/红队工具较重：metasploit ~938M、impacket ~89M、gophish ~16M。按需开启。
      # （旧 home/base/works/pwn.nix 注释/选项描述还提到 metasploit；当前 slice 实际只含
      # gophish/mimikatz/impacket/chisel，snort 作为 Linux-only exception 留在 pwn.nix。）
      pwn.penetration = [
        gophish
        mimikatz
        python313Packages.impacket
        chisel
      ];

      # 原 home/base/works/websec.nix：⚠️ 安全工具较重：nuclei ~135M、sqlmap ~33M、katana ~66M。按需开启。
      #
      # 原 home/base/works/forensic.nix 的空 slice 占位（未安装包；文件已删除）：
      # 分类1：磁盘镜像 & 恢复（Linux-only）
      # 分类2：文件雕刻 & 恢复（Linux-only）
      # 分类3：文件 & 元数据解析（Linux-only）
      # 分类4：内存 & 系统取证（Linux-only）
      #
      # 原 home/base/works/reverse.nix 的空 slice 占位（未安装包；文件已删除）：
      # 分类1：逆向框架 & GUI（Linux-only）
      #   iaito
      # 分类2：动态调试 & 分析（Linux-only）
      #   strace                        # tags(desc): 调试分析 > 系统调用 > 追踪
      #   ltrace（strace 已覆盖调用追踪，使用频率低）
      #   ltrace                        # tags(desc): 调试分析 > 库调用 > 追踪
      #   valgrind                      # tags(desc): 调试分析 > 内存 > 泄漏检测
      #   rr（反向调试场景极少，需要时再启）
      #   rr                            # tags(desc): 调试分析 > 反向调试 > 录放
      # 分类3：二进制文件分析（Linux-only）
      #   pev
      #   pe-bear
      #   detect-it-easy
    };

    infra = {
      # 原 home/base/infra/baseline.nix：base CLI
      baseline = {
        tools = [
          openssh
          openssl
          age
          sops
        ];
      };

      # data/gh: infra/cloud-platform.yml
      cloud-platform = {
        # zsh-completions also ships a Cloud Foundry `_cf`；hiPrio 让 cf 自己的
        # zsh completion 在 buildEnv 冲突中胜出（原 cf.nix 注释）。
        cloudflare = [ (pkgs.lib.hiPrio cf) ];
        # rclone + sops-rendered rclone.conf (R2)；配置在 cloud-platform/rclone.nix。
        rclone = [ rclone ];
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
