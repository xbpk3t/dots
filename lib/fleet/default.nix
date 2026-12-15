# Fleet registry：节点发现（nodes.nix）之上的派生视图与部署构造器。
#
# 分层：
#   nodes.nix   唯一走 hosts/ 树的地方，产出 node attrset（事实）
#   common.nix  节点归一化与谓词（comments 兜底 / 地址 / lifecycle）
#   views.nix   网络视图（tailnet / derper / singbox / nezha）
#   deploy.nix  部署路由 + deploy-rs 节点构造器
#   checks.nix  可在 nix-unit 里逐条断言的不变量
#
# 本文件只做再导出，是 fleet 的公共 API 面；单机身份/配置不要加到这里，
# 它们属于 hosts/<name>/。
{ lib }:
let
  nodes = import ./nodes.nix { inherit lib; };
  common = import ./common.nix { inherit lib; };
  views = import ./views.nix { inherit lib; };
  deploy = import ./deploy.nix { inherit lib; };
  checks = import ./checks.nix { inherit lib; };
in
{
  inherit (nodes)
    nodes
    allNodes
    hasHome
    primaryUser
    ;

  inherit (common)
    primaryHostForNode
    ;

  inherit (views)
    tailnetNodes
    derperNodes
    singboxServers
    ;

  inherit (deploy)
    deployRoutes
    deployableNodes
    deployTarget
    deployRsNode
    deploySmHmNode
    mkDeployNode
    ;

  inherit checks;

  nezha = {
    hub = views.nezhaHub;
    server = views.nezhaServer;
    defaultPort = views.nezhaDefaultPort;
  };
}
