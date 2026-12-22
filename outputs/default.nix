{
  config,
  inputs,
  lib,
  ...
}:
let
  # 当前仓库明确支持的 target systems。
  # why: flake-parts 的 perSystem 会基于这里展开；每个条目都会实例化一套 nixpkgs，
  #   所以只列真正有节点的平台（aarch64-linux 随 nixos-avf 一起移除）。
  supportedSystems = [
    "aarch64-darwin"
    "x86_64-linux"
  ];

  # 仓库内自定义 lib，供 hosts/modules/home 共享。
  mylib = import ../lib { inherit lib; };

  # globals 现在是 den.schema.conf 上的类型化 option（modules/den/globals.nix）。
  # perSystem 与 specialArgs 仍需要它的纯值，所以从同一份 lib/meta/facts/globals.nix 读。
  globals = import ../lib/meta/facts/globals.nix;

  # pkgs 构造 + specialArgs 装配收口在 lib/special-args.nix；
  # perSystem 只用 genSpecialArgs，host 侧用 mkSpecialArgs。
  specialArgsLib = import ../lib/special-args.nix { inherit inputs globals; };
  inherit (specialArgsLib)
    genSpecialArgs
    ;

  # 将多个 host 输出合并为一份标准输出结构。
  # host 输出只含配置/deploy 节点；apps/packages 由 flake 层自己提供。
  # Per-system view over the configurations DEN produced.
  #
  # Phase 4 (LUC-645): den owns `flake.{nixos,darwin}Configurations`,
  # `flake.systemConfigs` and `flake.homeConfigurations`. This file no longer
  # builds configurations; it only groups den's outputs by system for the
  # per-system checks (host-eval).
  nodesBySystem = lib.groupBy (node: node.system) (builtins.attrValues mylib.fleet.nodes);

  namesOfKind =
    system: kind: map (n: n.name) (lib.filter (n: n.kind == kind) (nodesBySystem.${system} or [ ]));

  architectureOutputs = lib.genAttrs supportedSystems (
    system:
    let
      pick = kind: attrs: lib.filterAttrs (name: _: builtins.elem name (namesOfKind system kind)) attrs;
    in
    {
      nixosConfigurations = pick "nixos" (config.flake.nixosConfigurations or { });
      darwinConfigurations = pick "darwin" (config.flake.darwinConfigurations or { });
      systemConfigs = pick "sm" (config.flake.systemConfigs or { });
      # sm nodes contribute a home too (S2), plus kind=home standalone homes.
      homeConfigurations =
        pick "sm" (config.flake.homeConfigurations or { })
        // pick "home" (config.flake.homeConfigurations or { });
    }
  );

  unsupportedNodes = lib.filter (node: !(builtins.elem node.system supportedSystems)) (
    builtins.attrValues mylib.fleet.nodes
  );

  # perSystem 会直接取 architectureOutputs.${system}；每个 supported system 必须有节点。
  # architectureOutputs 现在由 genAttrs 对每个 supported system 生成，hasAttr 恒真；
  # 真正的节点覆盖要看 nodesBySystem，否则某个系统的节点被删空也不会报错。
  missingSystemHosts = lib.filter (system: !(builtins.hasAttr system nodesBySystem)) supportedSystems;

  # den 的 flake 输出是自定义命名。如果 den 没产出某个输出、或键名变了，
  # 上面 `or { }` 会把它静默变成空集，`nix flake check` 照样通过。
  # 这里用 fleet 的期望节点名和实际产出逐个比对，缺一个就报错。
  # 注意：只在 perSystem 里求值（那里能安全读 config.flake），顶层 assert
  # 读 config.flake 会触发 infinite recursion。
  smHomeNames =
    system:
    map (n: n.name) (
      lib.filter (n: n.kind == "sm" && mylib.fleet.hasHome n) (nodesBySystem.${system} or [ ])
    );
  missingOutputsFor =
    system:
    let
      check =
        label: expected: attrs:
        let
          missing = lib.filter (n: !(builtins.hasAttr n attrs)) expected;
        in
        lib.optional (missing != [ ]) "${system}/${label}: ${lib.concatStringsSep "," missing}";
      out = architectureOutputs.${system};
    in
    lib.flatten [
      (check "nixosConfigurations" (namesOfKind system "nixos") out.nixosConfigurations)
      (check "darwinConfigurations" (namesOfKind system "darwin") out.darwinConfigurations)
      (check "systemConfigs" (namesOfKind system "sm") out.systemConfigs)
      (check "homeConfigurations" (
        smHomeNames system ++ namesOfKind system "home"
      ) out.homeConfigurations)
    ];
  currentSystem = builtins.currentSystem or null;

  deployOutputs = import ./deploy.nix {
    inherit
      config
      inputs
      lib
      mylib
      currentSystem
      ;
  };

  factOutputs = import ./facts.nix {
    inherit config lib mylib;
  };
in
assert lib.assertMsg (unsupportedNodes == [ ])
  "fleet: nodes declare unsupported systems: ${
    lib.concatMapStringsSep ", " (n: n.name) unsupportedNodes
  }";
assert lib.assertMsg (
  missingSystemHosts == [ ]
) "flake: supported systems have no host outputs: ${lib.concatStringsSep ", " missingSystemHosts}";
{
  systems = supportedSystems;

  perSystem =
    { system, ... }:
    let
      specialArgs = genSpecialArgs system mylib;
      inherit (specialArgs) pkgs;
      architectureOutput = architectureOutputs.${system};
      checks = import ./checks.nix {
        inherit
          inputs
          lib
          mylib
          pkgs
          architectureOutput
          ;
        deployChecks = deployOutputs.deployChecksFor system;
        missingOutputs = missingOutputsFor system;
      };
      ciTools = mylib.ciTools { inherit pkgs; };
    in
    {
      # flake apps:
      # - deploy-rs: 统一部署入口
      # - nixos-facter: 直接暴露 fact collection CLI，便于 `nix run .#nixos-facter`
      apps = {
        deploy-rs = inputs."deploy-rs".apps.${system}.deploy-rs;
        default = inputs."deploy-rs".apps.${system}.default;
      }
      //
        lib.optionalAttrs
          (
            pkgs.stdenv.hostPlatform.isLinux
            && builtins.hasAttr "packages" inputs.nixos-facter
            && builtins.hasAttr system inputs.nixos-facter.packages
            && builtins.hasAttr "default" inputs.nixos-facter.packages.${system}
          )
          {
            nixos-facter = {
              type = "app";
              program = "${inputs.nixos-facter.packages.${system}.default}/bin/nixos-facter";
            };
          };

      # nix-android CLI: 只在 macOS controller 上暴露（手机连在 macos-ws）。
      packages = lib.optionalAttrs (system == "aarch64-darwin") {
        android-rebuild = inputs.nix-android.packages.${system}.android-rebuild;
      };

      inherit (checks) checks;
      inherit (checks) nix-unit;

      devShells = {
        # 开发环境：CI 与本地共享同一套工具，保证 pre-commit / linter 行为一致。
        # 工具清单唯一来源是 lib/meta/deriv/pkgs-views.nix 的 pre-commit view（与 home.packages 共用，见
        # home/base/works/devops/quality.nix），加/换 linter 只改一处。
        # 用法：CI 里 `nix develop -c prek run --all-files`；本地 `nix develop` 亦可。
        # 不含 docs-alfred（docs-cli 等由 home module + flake input 独立提供）。
        default = pkgs.mkShell {
          name = "dots-dev";
          packages = mylib.precommitTools { inherit pkgs; };
        };

        # infra 工具链：本地与 GitHub Actions 共用，避免 CI runner 上 ad-hoc 安装。
        # 包清单唯一来源是 lib/meta/deriv/pkgs-views.nix 的 infra view（与 home/base/works/devops/tf.nix 共用）。
        # 用法：`nix develop .#infra -c tofu version`。
        infra = pkgs.mkShell {
          name = "dots-infra";
          packages = lib.concatLists (lib.attrValues (mylib.infraTools { inherit pkgs; }));
          # terranix 在运行期 `import <nixpkgs> {}`；默认 NIX_PATH 是 flake
          # registry 的 `flake:nixpkgs`（不随 flake.lock 固定）。这里指向本 flake
          # 的 nixpkgs，保证 task tf:terranix 与 CI freshness 检查用同一份 lib。
          shellHook = ''
            export NIX_PATH="nixpkgs=${pkgs.path}"
          '';
        };

        # CI 工具链：按能力拆最小 devShell，workflow 用
        # `nix develop .#ci-* --command printenv PATH | ... >> "$GITHUB_PATH"`
        # 把工具放进 job PATH，后续 step 直接 `task ...`（Taskfile 保持薄任务）。
        # 用 mkShellNoCC 避免把 gcc/binutils 等 stdenv 编译器链拉进每个 CI job。
        # 清单来自 pkgs-views.nix 的 ci view；nushell 由 HM programs.nushell 管理、
        # 不入 facts，ci-pc / ci-size 在下方直接补上（CI runner 不跑 HM）。
        ci-task = pkgs.mkShellNoCC {
          name = "dots-ci-task";
          packages = ciTools.task;
        };

        ci-pc = pkgs.mkShellNoCC {
          name = "dots-ci-pc";
          packages = ciTools.pc ++ [ pkgs.nushell ];
        };

        ci-size = pkgs.mkShellNoCC {
          name = "dots-ci-size";
          packages = ciTools.task ++ [ pkgs.nushell ];
        };

        ci-infra = pkgs.mkShellNoCC {
          name = "dots-ci-infra";
          packages = ciTools.infra;
        };

        ci-check = pkgs.mkShellNoCC {
          name = "dots-ci-check";
          packages = ciTools.check;
        };
      };
    };

  flake = {
    # 跨 Nix / Terraform 共享的 infra facts，见 infra/facts.nix。
    # terranix stack 直接 import 该文件；这个 flake 输出只用于调试/查看。
    inherit (factOutputs) infraFacts;

    # nix-android: 手机配置只由 macOS（aarch64-darwin）作为 controller 驱动。
    androidConfigurations.phone = inputs.nix-android.lib.mkDevice {
      system = "aarch64-darwin";
      modules = [ (mylib.relativeToRoot "taskfile/nix/nix-android/phone.nix") ];
      lockFile = mylib.relativeToRoot "taskfile/nix/nix-android/apps.lock.json";
    };

    # 配置输出（nixosConfigurations / darwinConfigurations / systemConfigs /
    # homeConfigurations）由 den 产出，见 modules/den/hosts.nix。
    # LUC-645 Phase 4: 本文件不再定义它们。

    # 部署路由事实：deploy-rs / sm / ansible-hm 三条 track 的节点列表来源。
    inherit (deployOutputs) deployRoutes;
    inherit (deployOutputs) deploy;
    inherit (deployOutputs) hydraJobs;

    # 配置层事实（求值后）：实际 enabled systemd units + firewall。
    # 用 `nix eval --impure --json .#fleetFacts.<host>` 读取；只读、惰性。
    inherit (factOutputs) fleetFacts;

    # 机读 fleet 清单（调试/外部消费）。
    # infra 的 DNS/Tailscale terranix 直接 import lib/fleet，不依赖这个输出。
    inherit (factOutputs) fleetMetadata;
  };
}
