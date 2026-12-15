# lib/meta — 项目级事实（与 host 级 `hosts/**/meta.nix` 同一概念，不同尺度）

三个子目录，一个依赖方向：`tests/` → `deriv/` → `facts/`。

| 目录 | 内容 | 允许依赖 |
|---|---|---|
| `facts/` | 惰性清单 / 常量 / 映射：项目的唯一事实源 | 无（可接受 `{ pkgs }` 解析包名） |
| `deriv/` | 在 facts 之上做聚合 / 查表得到的视图 | `facts/` |
| `tests/` | nix-unit 断言 | `facts/`、`deriv/` |

## facts/

这里只放**声明的事实**——不是运行态探测。**不允许**：

- derivation / 构建逻辑
- 读 `fleet`、`hosts/**/meta.nix` 或其它 host 事实（那是派生视图，留在 `lib/` 下）
- 依赖 `lib` 做 policy 推导（如 memGiB → 调优档位）
- 跨条目聚合（拼接、跨 slice 的 flatten）：那是 `deriv/` 的事

判断一句话：**内容是"记下来的事实"就进来，是"算出来的结果"就出去。**

| 文件 | 事实 |
|---|---|
| `globals.nix` | 模型 id / gateway origin / 身份常量 |
| `app-ports.nix` | 应用发布端口 + Caddy upstream 注册表 |
| `infra-ports.nix` | 服务监听 / tailnet ACL 共享的裸端口常量 |
| `tailscale.nix` | role → 设备 tag + join key 映射 |
| `desktop-power-profile.nix` | TLP profile → 参数表 |
| `pkgs.nix` | 包归属 inventory（data/gh shelf → topic → slice），叶子全是 list |

"表 + 纯构造器/查表"算事实（如 `app-ports` 的 `mk/legacy`、`tailscale` 的
`roleInfo`、`desktop-power-profile` 的 `mkSettings`）。判据是**不读外部事实、
不做策略推导**；用什么算法把表拼起来不算。

## deriv/

只吃 `facts/` 的派生视图。目前只有 `pkgs-views.nix`（pre-commit / infra 两个
flatten view，被 `lib/default.nix` 以 `pkgsViews` 暴露）。加 view 前先确认它不是
新的事实——重复登记包归属属于 facts 的活。

## tests/

nix-unit 套件放这里，而不是与源码同目录：目录本身就是依赖方向的文档。
`pkgs-test.nix` 断言 facts 内部（叶子是 list、非空、互斥），
`pkgs-views-test.nix` 断言 deriv 只引用 facts 登记过的包。

## 不进来

读 fleet 的派生逻辑（`lib/fleet/`、`kernel-tuning.nix`、`hardware-profile.nix`、
`nix-cache-settings.nix`）留在 `lib/` 根。`nix-cache-settings.nix` 是消费者的
完整 SSOT（`caches` 表 + fleet 派生的 `niks3Url`），拆开只会多一道缝。
