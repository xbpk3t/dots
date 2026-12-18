{
  config,
  inputs,
  lib,
  mylib,
  currentSystem,
}:
let
  # deploy-rs 节点：den 不管部署，所以这里仍由仓库构建。
  # 与 Phase 3 之前不同的是：配置不再在这里构建，而是从 den 的输出里取。
  #
  # retired / 无 driver 的过滤由 lib/fleet 统一拥有（deployableNodes），
  # 这里只筛出走 deploy-rs 的节点。
  deployableNodes = lib.filterAttrs (
    _: node: node.deployDriver == "deploy-rs"
  ) mylib.fleet.deployableNodes;

  deployNodes = lib.mapAttrs (
    name: node:
    mylib.fleet.mkDeployNode {
      inherit name node;
      deployLib = inputs."deploy-rs".lib.${node.system};
      nixosConfiguration = config.flake.nixosConfigurations.${name} or null;
      darwinConfiguration = config.flake.darwinConfigurations.${name} or null;
      systemConfiguration = config.flake.systemConfigs.${name} or null;
      homeConfiguration = config.flake.homeConfigurations.${name} or null;
    }
  ) deployableNodes;

  # 仅收敛当前系统的 deploy nodes，供 deployChecks 使用。
  deployCurrent = {
    nodes = lib.filterAttrs (
      name: _: (mylib.fleet.nodes.${name}.system or null) == currentSystem
    ) deployNodes;
  };

  # deploy-rs 官方推荐把 deployChecks 接到 flake checks。
  # 注意：这里只在当前 system 上启用，避免无意义的跨系统检查。
  deployChecksFor =
    system:
    if
      currentSystem != null
      && system == currentSystem
      && builtins.hasAttr currentSystem inputs."deploy-rs".lib
    then
      inputs."deploy-rs".lib.${currentSystem}.deployChecks deployCurrent
    else
      { };
in
{
  inherit deployNodes deployChecksFor;

  # 部署路由事实：deploy-rs / sm / ansible-hm 三条 track 的节点列表来源。
  deployRoutes = mylib.fleet.deployRoutes;

  deploy = {
    nodes = deployNodes;
  };

  # Hydra 构建目标：参与自动部署（deploy.auto）的 NixOS 主机。
  #
  # Why 一个 flake 级别的 hydraJobs 而不是每台一个 jobset：
  #   Hydra 的 flake jobset 把 `hydraJobs` 的整个嵌套 attrset 当作 job tree，
  #   所以新增 host 只需改 flake，不用动 Hydra 里的 jobset 定义。
  #
  # 为什么只收 deploy.auto 节点：这个 jobset 的唯一职责是给 per-host
  # tested channel 做「构建成功」门禁（见 modules/nixos/infra/hydra.nix），
  # 只有这些节点有 comin 消费分支。desktop 等节点收进来只会让 eval
  # 在 stylix/KDE 的 IFD 上失败（Hydra 禁用 import-from-derivation），
  # 且一个 worker 崩溃会拖垮整次 eval —— 实际上它们从未构建成功过。
  #
  # job 命名 `<system>.<host>`（博客方案）而不是裸 host 名：channel hook
  # 用 job 名派生 per-host tested 分支并按 system 过滤，命名里带 system
  # 让未来支持多架构构建时 hook 逻辑不用改。
  #
  # 只收 nixosConfigurations：sm / darwin / hm 不走这条链路。
  hydraJobs =
    lib.mapAttrs'
      (
        name: cfg:
        let
          system = cfg.config.nixpkgs.hostPlatform.system;
        in
        lib.nameValuePair "${system}.${name}" cfg.config.system.build.toplevel
      )
      (
        lib.filterAttrs (name: _: (mylib.fleet.nodes.${name}.deploy or { }).auto or false) (
          config.flake.nixosConfigurations or { }
        )
      );
}
