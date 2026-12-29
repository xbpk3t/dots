{ lib }:
let
  inherit (import ./common.nix { inherit lib; }) allNodes primaryHostForNode;
  svc = import ../meta/facts/svc.nix;

  tailnetNodes = lib.filterAttrs (_: node: node ? tailscale && node.tailscale ? ip) allNodes;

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

  nezhaDefaultPort = svc.services.nezha.port;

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
