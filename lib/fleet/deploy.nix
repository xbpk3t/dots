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

  deployableNodes = lib.filterAttrs (
    _: node: node.deployDriver != null && !(isRetired node)
  ) allNodes;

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
    sshOpts = sshOptsFor node null;
    auto = (node.deploy or { }).auto or false;
    lifecycle = lifecycleOf node;
    inherit (node) system;
  }) deployableNodes;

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
      hostname = ssh.host or (primaryHostForNode name node);
      sshUser = ssh.user or defaultSshUser;
      sshOpts = sshOptsFor node null;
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
        user = "root";
        path = deployLib.activate.nixos nixosConfiguration;
      };
    };

  deploySmHmNode =
    {
      name,
      node,
      systemToplevel,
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
        system = {
          user = "root";
          path = deployLib.activate.custom systemToplevel smActivate;
        };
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

  mkDeployNode =
    {
      name,
      node,
      deployLib,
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
