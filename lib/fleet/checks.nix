# Fleet 不变量：可在 nix-unit 里逐条断言。
#
# 键以 `test-` 开头，值必须是布尔（见 lib/fleet/host-metadata-test.nix 的机械转换）。
#
# 这里只放「schema/断言拦不住」的不变量：den 的 strict 只做名字级校验（未声明
# 字段会报错），**不做类型校验**，所以硬件完整性、deploy.auto 是否 bool、
# 嵌套字段白名单等仍必须留在这里。
#
# 由构造保证的不写成测试（假绿）：
#   - hostName == node key：nodes.nix 从路径派生并拒绝 meta 自带 hostName
#   - deployDriver 合法性 / home 不走 deploy-rs：nodes.nix 的 assert 已保证
{ lib }:
let
  inherit (import ./common.nix { inherit lib; })
    every
    nodeList
    commentsOf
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

  # DERP 节点必须声明非空 domain/dnsKey 和 publicIpv4；
  # 否则 derperNodes 会直接 throw，这个 check 让 nix-unit 也能提前报红。
  "test-derper-node-complete" = every (node: !(node ? derper) || derperNodeComplete node);

  "test-derper-domain-unique" =
    let
      domains = map (node: node.derper.domain) (
        lib.filter (node: node ? derper && node.derper ? domain) nodeList
      );
    in
    lib.length domains == lib.length (lib.unique domains);

  # dnsKey 是 Terraform records 的 for_each key；重复会静默覆盖其中一条。
  "test-derper-dns-key-unique" =
    let
      keys = map (node: node.derper.dnsKey) (
        lib.filter (node: node ? derper && node.derper ? dnsKey) nodeList
      );
    in
    lib.length keys == lib.length (lib.unique keys);

  "test-nezha-hub-at-most-one" =
    lib.length (lib.filter (node: node.nezha.hub or false) nodeList) <= 1;

  # sing-box 节点必须能从公网被 client 访问：显式 server 或 publicIpv4。
  # singboxServers 的 tailnet fallback 只作为兜底，不作为公网代理的部署方式。
  "test-singbox-server-address" = every (
    node: !(node ? singbox) || node.singbox ? server || node ? publicIpv4
  );

  # 每个节点必须有可寻址的 tailscale.ip 或 ssh.host，避免 primaryHostForNode 回退到节点名。
  "test-node-addressable" = every (
    node: (node.tailscale.ip or null) != null || (node.ssh.host or null) != null
  );

  "test-deploy-route-host" = lib.all (route: route.host != "") (lib.attrValues deployRoutes);

  # `deploy.auto` 是「该节点参与自动部署」的**唯一声明点**：它直接决定
  # `modules.infra.comin.enable`（见 modules/nixos/infra/comin.nix），
  # 所以声明与行为不会再脱钩。
  #
  # 1) 必须是 bool —— 否则 `comin.enable` 会拿到一个非 bool，报错点离声明处很远。
  "test-deploy-auto-bool" = every (node: builtins.isBool ((node.deploy or { }).auto or false));

  # 2) `auto = true` 只允许 NixOS：comin 只在 NixOS 上跑（sm/hm/darwin 走
  #    ansible / deploy-rs 的手动路径）。给它们写 true 不是「暂时没启用」，
  #    而是声明了一个不存在的能力——直接让 test 失败，别等线上发现。
  #
  # `isBool` 短路不是为了容错，而是为了把非 bool 的报错留给上面那条：
  # 直接写 `!auto` 会让类型错误在这里炸成求值崩溃（`!` 要求 bool），
  # 失败信息指向 `!` 而不是「你写错了类型」。
  "test-deploy-auto-only-nixos" = every (
    node:
    let
      a = (node.deploy or { }).auto or false;
    in
    !(builtins.isBool a && a) || node.kind == "nixos"
  );

  # comments 是人工维护的声明字段。den strict 只校验字段名、
  # 不校验类型（见 modules/den/schema.nix），所以类型与一致性在这里兜底。
  "test-comments-present" = every (node: node ? comments);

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
      online = (commentsOf node).online or null;
    in
    online == null || builtins.isBool online
  );

  # online 是人工快照；要求显式声明，避免新 host 漏写后 agent 只能猜。
  "test-online-present" = every (node: (commentsOf node) ? online);

  # retired 是“不再运维”的强声明，不能同时宣称在线。
  "test-retired-offline" = every (
    node: lifecycleOf node != "retired" || ((commentsOf node).online or null) != true
  );

  "test-owner-type" = every (
    node:
    let
      owner = (commentsOf node).owner or null;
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

  # billing 只对 vm/pa 且由自己付费的机器出现；且必须有 provider。
  "test-billing-form" = every (
    node:
    let
      c = commentsOf node;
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
      c = commentsOf node;
    in
    !(c ? billing) || ((hostingOf node).provider or null) != null
  );

  "test-billing-end-date-format" = every (
    node:
    let
      b = (commentsOf node).billing or null;
    in
    b == null
    || (b.endDate or null) == null
    || builtins.match "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]" b.endDate != null
  );

  "test-billing-auto-renew-type" = every (
    node:
    let
      b = (commentsOf node).billing or null;
    in
    b == null || (b.autoRenew or null) == null || builtins.isBool (b.autoRenew or null)
  );

  "test-notes-type" = every (
    node:
    let
      v = (commentsOf node).notes or null;
    in
    v == null || builtins.isString v
  );

  # SSH 登录用户只由 ssh.user 决定；deploy.sshUser 不是有效契约。
  "test-no-deploy-ssh-user" = every (node: (node.deploy.sshUser or null) == null);

  # 用户身份是 flake globals.identity，不允许回流到 per-node meta。
  "test-no-per-node-identity" = every (node: !(node ? user) && !(node ? time) && !(node ? editor));

  # 硬件事实只放 hostMeta.hardware；mode/profile 是策略，不进 meta。
  "test-hardware-facts-only" = every (
    node:
    let
      hardware = node.hardware or { };
    in
    !(hardware ? mode) && !(hardware ? profile)
  );

  # 一旦声明 hardware，就必须提供完整事实，避免 mkSysctl 缺参。
  "test-hardware-complete" = every (
    node:
    let
      hardware = node.hardware or null;
    in
    hardware == null
    || (hardware ? cpuCores && hardware ? memGiB && hardware ? bwMbps && hardware ? rttMs)
  );
}
