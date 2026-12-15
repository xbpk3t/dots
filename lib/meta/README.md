# lib/meta — 项目级事实（与 host 级 `hosts/**/meta.nix` 同一概念，不同尺度）

这里只放**惰性清单 / 常量 / 映射**：项目的唯一事实源，被多处消费，漂移代价高。

## 成员规则

可以接受 `{ pkgs }` 来解析包名；**不允许**：

- derivation / 构建逻辑
- 读 `fleet`、`hosts/**/meta.nix` 或其它 host 事实（那是派生视图，留在 `lib/` 下）
- 依赖 `lib` 做 policy 推导（如 memGiB → 调优档位）

判断一句话：**内容是"记下来的事实"就进来，是"算出来的结果"就留在外面。**

## 当前成员

| 文件 | 事实 |
|---|---|
| `globals.nix` | 模型 id / gateway origin / 身份常量 |
| `app-ports.nix` | 应用发布端口 + Caddy upstream 注册表 |
| `infra-ports.nix` | 服务监听 / tailnet ACL 共享的裸端口常量 |
| `tailscale.nix` | role → 设备 tag + join key 映射 |
| `desktop-power-profile.nix` | TLP profile → 参数表（+ 查表合并，未知名抛错） |
| `infra-tools.nix` | OpenTofu / terranix 工具清单 |
| `precommit-tools.nix` | pre-commit hook 依赖工具清单 |

"表 + 纯构造器/查表"算事实（如 `app-ports` 的 `mk/legacy`、`tailscale` 的
`roleInfo`、`desktop-power-profile` 的 `mkSettings`）。判据是**不读外部事实、
不做策略推导**；用什么算法把表拼起来不算。

派生视图（`fleet/`、`kernel-tuning.nix`、`hardware-profile.nix`、
`nix-cache-settings.nix`）**不进来**。`nix-cache-settings.nix` 是消费者的
完整 SSOT（`caches` 表 + fleet 派生的 `niks3Url`），拆开只会多一道缝。
