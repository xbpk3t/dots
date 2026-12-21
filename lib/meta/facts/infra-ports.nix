# 内部服务的监听端口：单一事实来源。
#
# 与 lib/meta/facts/app-ports.nix（应用发布 / Caddy upstream 侧）的分工：本文件只放
# 被服务监听、host 客户端配置、tailnet ACL 和 ACL tests 共享的裸常量。
#
# 这些端口出现在四个互不相邻的地方，必须保持一致：
#   1. 服务自己的监听配置（模块的 option 默认值）
#   2. host 侧的客户端配置（substituter URL、Hydra URL）
#   3. tailnet ACL 的 grant（放行 src → dst:port）
#   4. ACL 的 tests（回归断言）
#
# 之前它们是各写一遍的字面量，改端口时 ACL 不会跟着变，表现为「服务在跑但
# 访问被控制面静默拒绝」，排查成本很高。集中到这里之后，改一处即可。
{
  # Hydra UI / REST。dev 上的 hydra-server 监听此端口。
  hydraPort = 3000;

  # niks3 read-proxy / push API。dev 上的 niks3-server 监听此端口，
  # 同时是所有 host 的 substituter 端口。
  niks3Port = 5753;

  # Magpie WebUI 的 tailnet 监听口（dev 上 Caddy 监听 :3430 → 反代 3431）。
  # 3431 是 compose 发布 / Caddy upstream 侧，登记在 lib/meta/facts/app-ports.nix。
  magpiePort = 3430;

  # Gatus 状态页 / external-endpoint push API。dev 上监听，tailnet ACL 放行。
  gatusPort = 8080;
}
