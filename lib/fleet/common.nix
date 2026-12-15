# Fleet 共享的节点归一化与谓词。
#
# views / deploy / checks 都从 nodes.nix 拿到原始节点后需要同一套读法：
# comments 缺失时怎么兜底、地址怎么挑、lifecycle 缺省是什么。放在这里，
# 避免三个消费者各写一份默认值（那正是漂移的来源）。
{ lib }:
let
  inherit (import ./nodes.nix { inherit lib; })
    allNodes
    primaryUser
    ;

  # 按优先级挑一个“主机地址”作为部署/连接默认值。
  # tailnet 优先：sshd 统一经 tailnet 访问，公网 IP 只保留给 DNS/代理等对外服务。
  primaryHostForNode = name: node: node.tailscale.ip or node.ssh.host or name;

  # comments 是人工维护的运维元数据；缺失时按最保守的默认值处理。
  # 注意：`maybe submodule` 的缺省值是 null，不能只用 `or {}`（属性存在但值为
  # null 时 `or` 不会兜底），否则未来漏写 hosting 会变成 eval 错误而不是 check 报红。
  commentsOf =
    node:
    let
      c = node.comments or null;
    in
    if c == null then { } else c;

  hostingOf =
    node:
    let
      h = (commentsOf node).hosting or null;
    in
    if h == null then { } else h;

  lifecycleOf = node: (commentsOf node).lifecycle or "active";

  # retired 节点不再参与部署；lifecycle 缺省视为 active。
  # 这是强语义：retired 的机器只保留配置留档，deploy 入口不应再看到它。
  isRetired = node: lifecycleOf node == "retired";

  defaultDeploySshUser =
    node: if node.kind == "darwin" || node.kind == "sm" then primaryUser else "root";

  nodeList = lib.attrValues allNodes;
  every = pred: lib.all pred nodeList;
in
{
  inherit
    allNodes
    nodeList
    every
    primaryUser
    primaryHostForNode
    commentsOf
    hostingOf
    lifecycleOf
    isRetired
    defaultDeploySshUser
    ;
}
