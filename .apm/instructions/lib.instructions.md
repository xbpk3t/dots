---
description: Rules for shared lib, lib/meta facts, and lib/drift audits
applyTo: "lib/**"
---

# lib

## rules

### must

- `lib/fleet/nodes.nix` 是唯一遍历 `hosts/` 的地方；`lib/special-args.nix` 收口 pkgs/specialArgs 装配。
- `lib/meta/` 依赖方向固定为 `tests/` → `deriv/` → `facts/`；`deriv/` 只依赖 `facts/`。
- `lib/meta/facts/` 只放声明的惰性清单/常量/映射（表 + 纯构造器/查表算事实，可接受 `{ pkgs }` 解析包名）。
- `lib/meta/tests/` 统一放 `lib/meta` 测试。
- `lib/meta/deriv/` 新增 view 前先确认它不是新事实；重复登记包归属属于 `facts/` 的职责。
- 读 fleet 的派生逻辑（`kernel-tuning`、`hardware-profile`、`nix-cache-settings` 等）留在 `lib/` 根，不放进 `lib/meta/facts/`。
- `nix-cache-settings.nix` 保持消费者完整 SSOT（caches 表 + fleet 派生的 niks3Url），不拆分。
- `lib/drift/inventory.nix` 是手工事实源；`accepted` 必须写 `reason`。
- `service` 填 `units`，`config-file` 填 `paths`。
- runner 产出的 `pass/fail/unknown/loose/skipped` 不写回 inventory。
- drift detectors 为纯 eval + nix-unit；入口 `task nix:drift`、`task nix:drift:probe`、`task nix:drift:guard`。
- runner 在 `taskfile/.nu/drift/`；唯一交付物是 `.drift/drift.md`。
- drift CI 永远 success（finding 是数据，除非 audit 自身崩溃）；报告按 `reportHash` 去重。

### must not

- `lib/meta/facts/` 禁止 derivation/构建逻辑、读取 `fleet` 或 `hosts/**/meta.nix`、依赖 `lib` 做策略推导、跨条目聚合（拼接/flatten 归 `deriv/`）。
