{
  inputs,
  lib,
  mylib,
  pkgs,
  architectureOutput,
  deployChecks,
  missingOutputs,
}:
let
  libChecks = import ../tests {
    inherit pkgs;
    inherit (pkgs) lib;
  };

  # nix-unit suites：统一在此装配（lib/meta 的套件在 lib/meta/tests/，见 lib instruction）。
  nixUnitSuites = [
    (import ../lib/fleet/host-metadata-test.nix { inherit (mylib) fleet; })
    (import ../lib/kernel-tuning-test.nix { inherit (mylib) kernelTuning; })
    (import ../lib/hardware-profile-test.nix { inherit (mylib) hardwareProfile; })
    (import ../lib/meta/tests/desktop-power-profile-test.nix { inherit (mylib) desktopPowerProfile; })
    (import ../lib/meta/tests/tailscale-test.nix { inherit lib; })
    (import ../lib/mihomo/outbounds-test.nix { inherit lib; })
    (import ../lib/drift/inventory-test.nix { drift = import ../lib/drift { inherit lib; }; })
    (import ../lib/drift/detectors/package-absorption-test.nix { inherit lib; })
    (import ../lib/meta/tests/pkgs-test.nix {
      inherit pkgs lib;
      inherit (mylib) pkgsMeta;
    })
    (import ../lib/meta/tests/pkgs-views-test.nix {
      inherit pkgs lib;
      inherit (mylib) pkgsMeta pkgsViews;
    })
    (import ../tests/core-baseline-test.nix { inherit lib; })
  ];
  nixUnitTests = builtins.foldl' (acc: suite: acc // suite) { } nixUnitSuites;
  nixUnitTestCount = builtins.foldl' (
    total: suite: total + builtins.length (builtins.attrNames suite)
  ) 0 nixUnitSuites;

  # Host evaluation 契约检查：保证当前 system 下注册的每个
  # nixosConfigurations / darwinConfigurations 都能被完整求值。
  #
  # 为什么必须存在：
  #   `nix flake check` 默认 *不会* 触发 `nixosConfigurations.*` 的求值；
  #   它只检查 `checks.<system>.*` / `packages.<system>.*` / `apps.<system>.*`。
  #   于是像 `home.stateVersion` 未定义、`home/base` 误注释这种问题，
  #   只在 `nix run .#deploy-rs -- .#<host>` 真去 deploy 时才会爆，
  #   构成了「绿色 CI + 红色 deploy」的盲区。
  #
  # 工作机制（轻量但严格）：
  #   - `toString cfg.config.system.build.toplevel.drvPath` 触发 host
  #     的完整 module evaluation（求 .drv hash 必须 eval 所有 option）。
  #   - `toString` 同时 strip 掉 string context，导致 runCommand 看到的
  #     是字面量 path，*不会* 把 toplevel 列为 build dependency。
  #   - 结果：check 失败 ⇔ eval 失败；check pass *不* 触发 host build，
  #     成本接近 0，但能挡住 stateVersion / option collision / 缺 import
  #     等所有静态可发现的 deploy-time eval error。
  #
  # 命名约定：
  #   `host-eval-<hostname>`，便于 `nix flake check` 输出中肉眼定位。
  # 覆盖三类出口（S4 起含 sm 轨）：
  #   - nixosConfigurations / darwinConfigurations：config.system.build.toplevel.drvPath
  #   - systemConfigs（sm）：config.build.toplevel.drvPath
  #   - homeConfigurations（standalone HM）：activationPackage.drvPath
  # 注意：host-eval 只覆盖「当前求值 system」（architectureOutputs.${system}）。
  #   例如 sm-vps-tc 是 x86_64-linux，它在 Darwin 上求值 flake check 时不会生成
  #   host-eval-sm-vps-tc（只有 x86_64-linux 的 check 才会）。CI 若跑在 Darwin，
  #   sm 轨的 eval 门禁不会触发——需在 x86_64-linux 的 job 上才有意义。
  hostEvalChecks =
    let
      arch = architectureOutput;
      allHosts = (arch.nixosConfigurations or { }) // (arch.darwinConfigurations or { });
      allSystems = arch.systemConfigs or { };
      allHomes = arch.homeConfigurations or { };
      # builtins.seq 先把目标 drvPath 求值到 WHNF（这必须完整 eval 整个配置，
      # 正是契约检查的核心），再返回固定字面量。
      # Why: 若直接把 `drvPath`（带 store context）传给 runCommandLocal，会被当成
      # build input 而真的去构建整台系统（nix flake check 每次构建上万 derivations）。
      # seq 剥离 context → check 只做 eval，秒级完成；同理也不会残留 unused binding。
      mkEvalCheck =
        prefix: drvPath:
        pkgs.runCommandLocal "${prefix}" { } (builtins.seq drvPath ''echo "eval-ok" > $out'');
      mkHostEval =
        name: cfg:
        lib.nameValuePair "host-eval-${name}" (
          mkEvalCheck "host-eval-${name}" cfg.config.system.build.toplevel.drvPath
        );
      # sm systemConfigs：config.build.toplevel（与 nixos 结构一致）
      mkSystemEval =
        name: cfg:
        lib.nameValuePair "host-eval-${name}" (
          mkEvalCheck "host-eval-${name}" cfg.config.build.toplevel.drvPath
        );
      # standalone HM：顶层 activationPackage（deploy-rs activate.home-manager 期望的结构）
      mkHomeEval =
        name: cfg:
        lib.nameValuePair "hm-eval-${name}" (mkEvalCheck "hm-eval-${name}" cfg.activationPackage.drvPath);
    in
    (lib.mapAttrs' mkHostEval allHosts)
    // (lib.mapAttrs' mkSystemEval allSystems)
    // (lib.mapAttrs' mkHomeEval allHomes);
in
{
  # 注意：`checks` 是仓库默认质量闸门的统一入口。
  # deploy-rs checks 负责 deployment safety，libChecks 负责仓库内的基础回归测试，
  # hostEvalChecks 负责「flake 输出的每个 host 都能完整求值」的契约。
  #
  # output-names：den 的 flake 输出是自定义命名，`or { }` 会把「den 未产出 /
  # 改名」静默变成空集。这里断言 fleet 期望的节点名都在产出里（按 system）。
  #
  # C 类（本地包收编）已迁到 lib/drift + CI，不再挂 checks：
  # 见 lib/drift/detectors/package-absorption.nix 与 .github/workflows/maintenance.yml。
  checks =
    deployChecks
    // libChecks
    // hostEvalChecks
    // lib.optionalAttrs (missingOutputs != [ ]) {
      "output-names" = throw ''
        flake: den did not produce expected configuration outputs (or renamed them):
        ${lib.concatStringsSep "\n" missingOutputs}
      '';
    };

  # nix-unit：lib 纯函数单测（*-test.nix；lib/meta 的放在 lib/meta/tests/），
  # 由 nix-unit 的 flake-parts module 自动生成 checks.<system>.nix-unit，挂进 `nix flake check`。
  # - `inputs`：把 flake 顶层 inputs 整组透传给 nix-unit 的运行期 re-eval。
  #   Why: nix-unit 会在其 builder 的沙箱里重新求值 `self#tests.systems.<system>`，
  #   未注入的 input 会被当作“需重新 fetch 的 flake”，而沙箱无网络 → 直接失败；
  #   注入整组 inputs 就保证只在本机已 resolve 的 store 里取，零网络依赖。
  # - `tests`：lib 纯函数/宿主不变量断言 suite（kernel-tuning、hardware-profile、fleet、tailscale、mihomo outbounds）.
  # allowNetwork：仅注入顶层 inputs 还不够 —— 本仓是大 flake，含非顶层、也
  # 不 follow nixpkgs 的间接 input（如 flake-parts 的子输入 nixpkgs-lib）。
  # check 沙箱内重求值 `self` 需要它们，却无网（CI 上 `Could not resolve host: github.com`）。
  # nix-unit 官方为“依赖 flake inputs 的测试”开的开关：使本 check 变为
  # fixed-output derivation，构建沙箱内允许联网取缺失的间接 input。
  nix-unit = {
    allowNetwork = true;
    inherit inputs;
    # nix-unit 会静默忽略不以 `test` 开头的用例；`//` 合并同名会静默覆盖。
    # 在装配处统一断言，避免“测试假绿/漏跑”。
    tests =
      assert lib.assertMsg (lib.all (name: lib.hasPrefix "test" name) (
        builtins.attrNames nixUnitTests
      )) "nix-unit: every test case name must start with 'test'";
      assert lib.assertMsg (
        builtins.length (builtins.attrNames nixUnitTests) == nixUnitTestCount
      ) "nix-unit: duplicate test case name across suites";
      nixUnitTests;
  };
}
