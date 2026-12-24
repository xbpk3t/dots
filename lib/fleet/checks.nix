{ lib }:
let
  inherit (import ./common.nix { inherit lib; })
    every
    nodeList
    hostingOf
    lifecycleOf
    ;
  inherit (import ./deploy.nix { inherit lib; }) deployRoutes;
  inherit (import ./views.nix { inherit lib; }) derperNodeComplete tailnetNodes;
in
{
  "test-system-present" = every (node: node ? system);

  "test-stateVersion-non-empty" = every (node: (node.stateVersion or "") != "");

  "test-tailnet-ip-unique" =
    let
      ips = lib.map (node: node.tailscale.ip) (lib.attrValues tailnetNodes);
    in
    lib.length ips == lib.length (lib.unique ips);

  "test-derper-node-complete" = every (node: !(node ? derper) || derperNodeComplete node);

  "test-derper-domain-unique" =
    let
      domains = map (node: node.derper.domain) (
        lib.filter (node: node ? derper && node.derper ? domain) nodeList
      );
    in
    lib.length domains == lib.length (lib.unique domains);

  "test-derper-dns-key-unique" =
    let
      keys = map (node: node.derper.dnsKey) (
        lib.filter (node: node ? derper && node.derper ? dnsKey) nodeList
      );
    in
    lib.length keys == lib.length (lib.unique keys);

  "test-nezha-hub-at-most-one" =
    lib.length (lib.filter (node: node.nezha.hub or false) nodeList) <= 1;

  "test-singbox-server-address" = every (
    node: !(node ? singbox) || node.singbox ? server || node ? publicIpv4
  );

  "test-node-addressable" = every (
    node: (node.tailscale.ip or null) != null || (node.ssh.host or null) != null
  );

  "test-deploy-route-host" = lib.all (route: route.host != "") (lib.attrValues deployRoutes);

  "test-deploy-auto-bool" = every (node: builtins.isBool ((node.deploy or { }).auto or false));

  "test-deploy-auto-only-nixos" = every (
    node:
    let
      a = (node.deploy or { }).auto or false;
    in
    builtins.isBool a && (!a || node.kind == "nixos")
  );

  "test-deploy-hydra-job-implies-auto" = every (
    node:
    let
      deploy = node.deploy or { };
      hydraJob = deploy.hydraJob or false;
    in
    builtins.isBool hydraJob && (!hydraJob || (deploy.auto or false))
  );

  "test-deploy-auto-implies-hydra-job" = every (
    node:
    let
      deploy = node.deploy or { };
    in
    !(deploy.auto or false) || (deploy.hydraJob or false)
  );

  "test-lifecycle-valid" = every (
    node:
    builtins.elem (lifecycleOf node) [
      "active"
      "staging"
      "retired"
    ]
  );

  "test-online-type" = every (
    node:
    let
      online = node.comments.online or null;
    in
    online == null || builtins.isBool online
  );

  "test-online-present" = every (node: node.comments ? online);

  "test-retired-offline" = every (
    node: lifecycleOf node != "retired" || (node.comments.online or null) != true
  );

  "test-owner-type" = every (
    node:
    let
      owner = node.comments.owner or null;
    in
    owner == null || builtins.isString owner
  );

  "test-form-valid" = every (
    node:
    builtins.elem (hostingOf node).form [
      "physical"
      "vm"
      "pa"
    ]
  );

  "test-provider-type" = every (
    node:
    let
      v = (hostingOf node).provider or null;
    in
    v == null || builtins.isString v
  );

  "test-billing-form" = every (
    node:
    let
      c = node.comments;
    in
    !(c ? billing)
    || builtins.elem (hostingOf node).form [
      "vm"
      "pa"
    ]
  );

  "test-billing-provider" = every (
    node:
    let
      c = node.comments;
    in
    !(c ? billing) || ((hostingOf node).provider or null) != null
  );

  "test-billing-end-date-format" = every (
    node:
    let
      b = node.comments.billing or null;
    in
    b == null
    || (b.endDate or null) == null
    || builtins.match "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]" b.endDate != null
  );

  "test-billing-auto-renew-type" = every (
    node:
    let
      b = node.comments.billing or null;
    in
    b == null || (b.autoRenew or null) == null || builtins.isBool (b.autoRenew or null)
  );

  "test-notes-type" = every (
    node:
    let
      v = node.comments.notes or null;
    in
    v == null || builtins.isString v
  );

  "test-no-deploy-ssh-user" = every (node: (node.deploy.sshUser or null) == null);

  "test-no-per-node-identity" = every (node: !(node ? user) && !(node ? time) && !(node ? editor));

  "test-hardware-facts-only" = every (
    node:
    let
      hardware = node.hardware or { };
    in
    !(hardware ? mode) && !(hardware ? profile)
  );

  "test-hardware-complete" = every (
    node:
    let
      hardware = node.hardware or null;
    in
    hardware == null
    || (hardware ? cpuCores && hardware ? memGiB && hardware ? bwMbps && hardware ? rttMs)
  );
}
