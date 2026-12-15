# 部署路由 + deploy-rs 节点构造器。
#
# 只做「节点事实 → 部署目标」的投影，不构建配置：nixosConfiguration /
# homeConfiguration 等由 den 产出后传进来（kind 分发见本文件 mkDeployNode）。
#
# 与 views.nix 的分界：这里只关心 driver / SSH / profile 路由；
# derper / singbox / nezha 这些「网络视图」不在这里。
{ lib }:
let
  inherit (import ./common.nix { inherit lib; })
    allNodes
    primaryHostForNode
    lifecycleOf
    isRetired
    defaultDeploySshUser
    primaryUser
    ;

  # 可远程部署的节点：driver 由 nodes.nix 派生。这里只发布部署路由消费的最小事实，
  # hosts.nu / Ansible inventory 按 driver/kind 消费；自动部署由 comin（pull 模式）
  # 执行，手动部署走 deploy-rs；不把部署逻辑写进 Nix。
  deployableNodes = lib.filterAttrs (
    _: node: node.deployDriver != null && !(isRetired node)
  ) allNodes;

  # SSH opts 必须与 deploy-rs 完全一致：deployTarget 与 deployRoutes 共用这一份推导。
  # 不要在 deployRoutes 里另写一份，否则 pre-check/post-processing 会和 deploy-rs 漂移。
  sshOptsFor =
    node: defaultSshPort:
    let
      ssh = node.ssh or { };
      sshPort = ssh.port or defaultSshPort;
    in
    (ssh.opts or [ ])
    ++ lib.optionals (sshPort != null) [
      "-p"
      (toString sshPort)
    ];

  deployRoutes = lib.mapAttrs (name: node: {
    driver = node.deployDriver;
    inherit (node) kind;
    host = node.ssh.host or (primaryHostForNode name node);
    sshUser = node.ssh.user or (defaultDeploySshUser node);
    port = node.ssh.port or null;
    # Keep pre-check/post-processing SSH aligned with deploy-rs.
    sshOpts = sshOptsFor node null;
    # 无人值守部署策略：默认 false，必须由 host meta 显式 opt-in。
    # 不能用 deployDriver 推断：可远程部署 ≠ 可自动部署（USB/工作站/PA 都要排除）。
    auto = (node.deploy or { }).auto or false;
    lifecycle = lifecycleOf node;
    inherit (node) system;
  }) deployableNodes;

  # 所有 deploy-rs 节点共享的 SSH 目标解析（hostname / sshUser / sshOpts）。
  # NixOS / darwin / sm 的差异只在 profiles 与 rollback 策略，留在各构造器里。
  deployTarget =
    {
      name,
      node,
      defaultSshUser,
      remoteBuild ? true,
    }:
    let
      ssh = node.ssh or { };
    in
    {
      # What：部署目标地址（IP/域名/别名）。
      # Why：由 fleet registry 的 ssh.host/tailscale.ip 统一推导，避免重复填部署字段。
      hostname = ssh.host or (primaryHostForNode name node);
      # What：SSH 用户名。
      # Why：默认值由平台构造器给出，允许每个节点覆盖（node.ssh.user）。
      sshUser = ssh.user or defaultSshUser;
      # What：额外 SSH 参数（如端口）。
      # Why：deploy-rs 没有独立的 sshPort 字段，只能通过 sshOpts 传递。
      sshOpts = sshOptsFor node null;
      # What：是否在远端构建。
      # Why：与 Colmena 的 buildOnTarget 行为一致，避免本地负载。
      inherit remoteBuild;
    };

  deployRsNode =
    {
      name,
      node,
      nixosConfiguration,
      deployLib,
      defaultSshUser ? "root",
      remoteBuild ? true,
    }:
    deployTarget {
      inherit
        name
        node
        defaultSshUser
        remoteBuild
        ;
    }
    // {
      profiles.system = {
        # What：远端激活该 profile 的用户。
        # Why：NixOS 系统级激活必须以 root 执行。
        user = "root";
        # What：NixOS 系统 profile 的激活路径（系统 closure）。
        # Why：deploy-rs 通过 deployLib.activate.nixos 生成可执行的激活入口。
        path = deployLib.activate.nixos nixosConfiguration;
      };
    };

  # sm-vps 平行轨（非 NixOS）的 deploy-rs 节点构造。
  # 与 deployRsNode 的区别：
  #   - 两个 profile：`system`（system-manager）与 `home`（standalone HM）
  #   - `system` 用 activate.custom 包 system-manager-engine 的 activate（需 root → user = "root"）
  #   - `home` 用 activate.home-manager（以 SSH 用户激活用户 profile）
  #   - 默认 remoteBuild = true（与 deployRsNode 对齐：在目标机构建，Mac 零闭包下载。
  #     对抗验证：deploy-rs remote_build 用 nix copy -s --derivation + nix build --store ssh-ng://，
  #     本地 store 仅增量 eval 产物。R3 旧决策（false）是为容器跳板时代，真机应走 remote_build。）
  # 设计约束（与主航道隔离）：
  #   - 不修改 deployRsNode 的 activate.nixos 语义
  #   - system profile 的 user 固定为 root（sm 激活写 /etc、systemd、/var/lib）
  #     → deploy-rs 在 sshUser != root 时自动用 `sudo <user>` 包装（容器内 luck 有 NOPASSWD sudo）
  #   - profilesOrder 固定先 system 后 home（先建系统态再收敛用户态）
  deploySmHmNode =
    {
      name,
      node,
      # system-manager toplevel（config.build.toplevel）
      systemToplevel,
      # standalone HM 的 activationPackage（homeConfigurations.<name>.activationPackage）
      homeActivationPackage,
      deployLib,
      defaultSshUser ? primaryUser,
      remoteBuild ? true,
    }:
    let
      # sm 引擎激活：deploy-rs 先 nix-env --set 把 $PROFILE 指向 toplevel，
      # 再运行 activate 脚本；引擎读 $PROFILE 下的 etc/services 描述并落地。
      # 关键坑（Phase 8 实测）：
      # 1. --store-path 是 activate 子命令的参数（sm 1.1.0 语法），不是顶层参数。
      # 2. $PROFILE 是 /nix/var/nix/profiles/system 的 symlink 链（system -> system-1-link ->
      #    /nix/store/...），sm 引擎 TryFrom<PathBuf> 遇到「相对 symlink 目标」会报
      #    "not in nix store: system-1-link"。必须 readlink -f 解析到真实 store 路径。
      # 引擎本身不依赖 nix 命令（activate 只跑 preActivationAssertions + 应用状态）。
      smActivate = "REAL=\$(readlink -f \$PROFILE) && \$PROFILE/bin/system-manager-engine activate --store-path \$REAL";

      target = deployTarget {
        inherit
          name
          node
          defaultSshUser
          remoteBuild
          ;
      };
    in
    target
    // {
      # magic rollback：deploy-rs 0.1.0 的 canary 确认机制有确认竞态 bug——
      # home-manager 激活成功（远端已删 canary）后确认命令再删一次会失败并整节点
      # 回滚（实测：Activation succeeded → rm canary No such file → 误回滚）。
      # 关闭它：sm 激活失败本来就是报错（不静默半挂），home 激活幂等可重试；
      # 相比"激活成功被误回滚"，"失败不自动回滚"的代价更小（留手动重试）。
      # 若未来 deploy-rs 修了 canary 竞态，可考虑重开（deploy-rs confirmTimeout 单位=秒）。
      magicRollback = false;
      confirmTimeout = 600;
      profiles = {
        # 系统轨：sm 激活必须 root（写 /etc、systemd、/var/lib/system-manager）。
        system = {
          user = "root";
          path = deployLib.activate.custom systemToplevel smActivate;
        };
        # 用户轨：standalone HM 以 SSH 用户（luck）激活用户 profile。
        home = {
          user = target.sshUser;
          path = deployLib.activate.home-manager homeActivationPackage;
        };
      };
      profilesOrder = [
        "system"
        "home"
      ];
    };

  # 按 kind 把 den 已构建好的配置接成 deploy-rs 节点。
  # 配置构建归 den（den.hosts / den.homes），这里只做部署接线。
  #
  # Per kind:
  #   nixos  -> one `system` profile via deployLib.activate.nixos
  #   darwin -> one `system` profile via activate.custom ./activate
  #   sm     -> two profiles: `system` (system-manager) + `home` (standalone HM)
  #   home   -> no deploy nodes (ansible-hm is driven by the Taskfile instead)
  #
  # 返回 null 表示「不走 deploy-rs」；调用方按 deployDriver 过滤，
  # 所以 null 只在过滤条件与本函数不一致时才可能出现。
  mkDeployNode =
    {
      name,
      node,
      # deploy-rs 的 lib，按 node.system 取（调用方持有 inputs）。
      # 不在这里 import inputs：lib/fleet 只依赖 lib，保持可独立求值。
      deployLib,
      # Pre-built configurations from den. Only the ones this kind needs.
      nixosConfiguration ? null,
      darwinConfiguration ? null,
      systemConfiguration ? null,
      homeConfiguration ? null,
    }:
    let
      remoteBuild = node.deploy.remoteBuild or true;

      mkDarwinDeploy =
        (deployTarget {
          inherit name node remoteBuild;
          defaultSshUser = primaryUser;
        })
        // {
          magicRollback = node.deploy.magicRollback or false;
          profiles.system = {
            user = "root";
            path = deployLib.activate.custom darwinConfiguration.system "./activate";
          };
        };
    in
    if (node.deployDriver or null) != "deploy-rs" then
      null
    else if node.kind == "nixos" then
      deployRsNode {
        inherit
          name
          node
          deployLib
          nixosConfiguration
          remoteBuild
          ;
      }
    else if node.kind == "darwin" then
      mkDarwinDeploy
    else if node.kind == "sm" then
      deploySmHmNode {
        inherit
          name
          node
          deployLib
          remoteBuild
          ;
        systemToplevel = systemConfiguration.config.build.toplevel;
        homeActivationPackage = homeConfiguration;
      }
    else if node.kind == "home" then
      # Unreachable by construction (nodes.nix rejects home + deploy-rs), kept as a
      # loud failure instead of a silent skip.
      throw "fleet: kind=home node '${name}' cannot use deploy-rs"
    else
      throw "fleet: unsupported kind '${node.kind}' for node '${name}'";
in
{
  inherit
    deployableNodes
    deployRoutes
    sshOptsFor
    deployTarget
    deployRsNode
    deploySmHmNode
    mkDeployNode
    ;
}
