# Fleet 网络视图：从节点事实派生、供其他系统消费的表。
#
# 这些不是「节点本身」，而是节点在某维度上的投影（哪些节点有 tailnet、
# 哪些发布 DERP/singbox、唯一的 Nezha hub 是谁）。部署路由在 deploy.nix。
{ lib }:
let
  inherit (import ./common.nix { inherit lib; }) allNodes primaryHostForNode;

  tailnetNodes = lib.filterAttrs (_: node: node ? tailscale && node.tailscale ? ip) allNodes;

  # DERP 节点必须声明非空 domain/dnsKey 和 publicIpv4；否则 ACME/DNS 会漂移。
  derperNodeComplete =
    node:
    (node.derper.domain or "") != ""
    && (node.derper.dnsKey or "") != ""
    && (node.publicIpv4 or null) != null;

  # 发布给 TF DNS 的 DERP 节点视图。这里不静默过滤不完整节点：
  # 生成物漏掉一条记录会让 Terraform 删除已有 DNS record；直接 throw 更安全。
  derperNodes = lib.mapAttrs (
    name: node:
    if derperNodeComplete node then
      node
    else
      throw "fleet: incomplete derper meta for '${name}' (need derper.domain, derper.dnsKey, publicIpv4)"
  ) (lib.filterAttrs (_: node: node ? derper) allNodes);

  # 发布给 client 的 singbox server 视图：补 hostName 和 server。
  # server 解析顺序：显式 meta → publicIpv4 → tailnet/ssh 地址。
  singboxServers = lib.filter (s: s != null) (
    lib.attrsets.mapAttrsToList (
      name: node:
      if node ? singbox then
        node.singbox
        // {
          hostName = node.hostName or name;
          server = node.singbox.server or (node.publicIpv4 or (primaryHostForNode name node));
        }
      else
        null
    ) allNodes
  );

  # Nezha: exactly one node may declare `nezha.hub = true`. Agents derive
  # their dashboard address from that node, so the hub address stays in the
  # fleet registry instead of being duplicated in host modules.
  nezhaHub =
    let
      hubs = lib.filter (node: node.nezha.hub or false) (lib.attrValues allNodes);
    in
    if hubs == [ ] then
      null
    else if lib.length hubs > 1 then
      throw "fleet: multiple nodes declare nezha.hub = true"
    else
      builtins.head hubs;

  # Hub 端口的默认值只在这里维护；host 模块和 Nezha 模块都从这里取。
  nezhaDefaultPort = 8008;

  nezhaServer =
    if nezhaHub == null then
      throw "fleet: no node declares nezha.hub = true"
    else
      "${primaryHostForNode nezhaHub.hostName nezhaHub}:${
        toString (nezhaHub.nezha.port or nezhaDefaultPort)
      }";
in
{
  inherit
    tailnetNodes
    derperNodeComplete
    derperNodes
    singboxServers
    nezhaHub
    nezhaDefaultPort
    nezhaServer
    ;
}
