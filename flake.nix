rec {
  description = "NixOS for Me";

  # input 的排序/follows/命名规则见 `.apm/instructions/dots.instructions.md` 的
  # 「### flake.nix」。改这里前先读那一节。
  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";

    # den: aspect/entity 层的配置组合框架（LUC-645）。
    # 与 flake-parts 正交：den 管 host/user/aspect 求值，flake-parts 管 perSystem 输出。
    den.url = "github:denful/den";

    # import-tree: 递归收集模块树，替代 scanPaths 聚合器。
    # den.batteries.import-tree 也直接消费这个 input。
    import-tree.url = "github:denful/import-tree";

    # 两个 nixpkgs 输入，按「谁消费」区分，不按平台区分：
    # - nixpkgs：所有 host 的 pkgs 都从这里实例化（lib/special-args.nix 的 mkPkgs）
    # - nixpkgs-unstable：只用于 follow Darwin 生态 flake 的传递 nixpkgs
    #   （darwin / home-manager / sops-nix / stylix / determinate 等）
    # 两者上游分支不同（nixos-unstable / nixpkgs-unstable），所以不能合并。
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    # 声明与真实解析对齐：本 flake 图里顶层 nixpkgs 实际解析为 nixos-unstable。
    # 刷新用 `nix flake update`（全量）或 `nix flake update <input>`（局部）。
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # OS / HM 框架层：都 follow 上面的 nixpkgs，先声明在这里，后面的能力型 input 不再重复解释。
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    darwin = {
      # nix-darwin 跟随与 Darwin 生态其它 flake 相同的 nixpkgs 树。
      url = "github:lnl7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    determinate = {
      url = "https://flakehub.com/f/DeterminateSystems/determinate/*";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Chaotic Nyx：只取 CachyOS 内核（Phase 6 的 boot-time 实验）。
    # 不启用它的 overlay / 其他模块，避免 mesa/kernel 之外的包被动替换；
    # 内核包以 `inputs.chaotic.packages.<system>.linux_cachyos` 的形式直接消费。
    # 用 nyxpkgs-unstable 分支是上游给 unstable nixpkgs 的正式入口。
    chaotic = {
      url = "github:chaotic-cx/nyx/nyxpkgs-unstable";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keep nix-homebrew for compatibility
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";

      # stylix 的传递依赖 gnome-shell 指向 gitlab.gnome.org，而 Nix 的 gitlab
      # fetcher 走 /api/v4/projects/.../repository/archive.tar.gz，该端点在
      # 多数网络下返回 406，导致干净环境 / 新 CI runner 拉不到 input。
      # GitHub 镜像上有同一个 commit，换成它：树内容一致 → narHash 不变。
      inputs.gnome-shell = {
        url = "github:GNOME/gnome-shell/e0fdc4c13250e9a9b8ea9594c83925274f4a5dca";
        flake = false;
      };
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # Rex（Superlogical 的终端复用器，见 home/base/works/devops/rex/）。
    # 官方按频道发包：stable / preview / snapshot，每个频道是一个 tarball flake。
    # ⚠ 刻意**不加** `inputs.nixpkgs.follows`：它打的是预编译二进制，flake 自己
    # pin 了 nixpkgs-unstable；follow 只会造出不同的 store path，没有收益。
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";

    # agent-skills：本地 skills 的 ASN 分发器。上游 nixpkgs 同为 nixos-unstable，
    # follow 掉重复节点；bundle 会按本仓 nixpkgs 重建。
    agent-skills = {
      url = "github:Kyure-A/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mcp-servers-nix = {
      url = "github:natsukium/mcp-servers-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # WowType：微信输入法风格的 fcitx5 拼音引擎（自带雾凇词库 + 整句模型，纯离线）。
    # `release` 分支只在正式发版时被上游 CI 移到新 tag，等价于「跟正式版」；具体版本仍由 flake.lock 钉住。
    # 只消费 overlay（见 outputs/default.nix），让 addon 和 host 的 fcitx5 出自同一份 pkgs。
    wowtype = {
      url = "github:Gloridust/WowType/release";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # msime（水杉输入法）：同层的另一个 fcitx5 引擎（候选旁给英文释义/读音），
    # Linux 侧还带一个并列的 IBus engine，并自带 `nixosModules.default` = `programs.msime`
    # （插件、CLI 与 online/voice/clipboard 三个 provider 用户单元）。
    # 它把插件按使用方的 pkgs 构建，同样不存在 addon/fcitx5 不同源的问题。
    # 默认不启用，开关在 modules/nixos/desktop/fcitx5.nix。
    msime = {
      url = "github:metasequoiaime/msime";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nixos-cli - Modern NixOS management CLI
    nixos-cli = {
      url = "github:water-sucks/nixos";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-facter = {
      url = "github:nix-community/nixos-facter";
      # 上游 flake 默认跟 nixpkgs-unstable；follow 同一棵树，去掉重复 lock 节点。
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # nix-topology: 从 flake 的 nixosConfigurations 自动生成舰队拓扑 SVG
    nix-topology = {
      url = "github:oddlama/nix-topology";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    "deploy-rs" = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # comin：pull 模式部署 agent，每台主机本地 eval + switch。
    comin = {
      url = "github:nlewo/comin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # niks3：S3-backed binary cache。Hydra 构建产物经 post-build-hook 推送，
    # 各 host 从它 substitute（不再本地编译）。
    niks3 = {
      url = "github:Mic92/niks3";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # NixOS as a WSL2 distribution（Windows Server 2022 PA: 0cadhjae-vmez89）。
    # 上游 release 仍是 26.05 线；模块跟 main，switch 时随仓库 nixpkgs 走。
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nix unit testing tools
    nix-unit.url = "github:nix-community/nix-unit";

    # docs-alfred：docs/data workspace 的 Go CLI（docs-cli / data-cli / skx / ccx …）。
    # 跟 main：push 后 `nix flake update docs-alfred` 取新 commit。
    # nixpkgs follows 避免仓库里出现第二份 nixpkgs。
    docs-alfred = {
      url = "github:xbpk3t/docs-alfred";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # system-manager: 非 NixOS Linux 的系统级声明管理（sm-vps 平行轨）
    system-manager = {
      url = "github:numtide/system-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nix-android: 声明式手机状态（apps/settings），controller 固定在 macOS。
    # 跟随每周 flake.lock 更新；alpha 工具，周更后在 macOS 跑 android:phone:plan 冒烟。
    nix-android = {
      url = "github:devindudeman/nix-android";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        # den：aspect/entity 求值层（LUC-645 Phase 1）。
        # 与 flake-parts 共存：den 负责 den.hosts/den.aspects → configurations，
        # flake-parts 继续负责 perSystem（checks/devShells/topology/apps）。
        inputs.den.flakeModule
        # hosts/**/meta.nix → den.hosts / den.homes（meta.nix 即 host entity）。
        ./modules/den/hosts.nix
        ./modules/den/users.nix
        ./modules/den/aspects.nix
        ./modules/den/instantiate.nix
        # nix-unit 的 flake-parts module：提供 perSystem.nix-unit.{inputs,tests}，
        # 并自动生成 checks.<system>.nix-unit（随 `nix flake check` 一起跑）。
        # Why: 用它把 host 元数据一致性断言挂进默认质量闸门，与现有写好的 mkEvalCheck 互补。
        inputs.nix-unit.modules.flake.default
        # globals：类型化 option 挂在 den.schema.conf 上（所有 entity 继承）。
        ./modules/den/globals.nix
        # ports：端口注册表的 typed option（值来自 lib/meta/facts/app-ports.nix）。
        ./modules/den/ports.nix
        # meta.nix 的类型化 schema + den strict 实体校验。
        ./modules/den/schema.nix
        ./outputs
      ]
      ++ [
        # flake-parts module: 提供 perSystem `topology` 配置，用于 README 舰队拓扑图。
        inputs.nix-topology.flakeModule
      ];
    };
}
