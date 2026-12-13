# lib/drift

本地声明式实现与上游能力之间的生命周期审计。

- **事实源**：`inventory.nix`（手工维护，按 implementation 一条）。
- **静态 detector**：`detectors/*.nix`（纯 eval，nix-unit 测试）。
- **runner**：`.taskfile/.nu/drift/main.nu`（Nushell）。
- **CI**：`.github/workflows/drift.yml`（schedule）与 `drift-guard.yml`（PR）。

## 快速使用

```bash
task nix:drift          # CI 模式：静态 + Linux 沙箱 probe
task nix:drift:probe    # host-local probe
task nix:drift:guard    # PR advisory guard
```

## inventory

状态：

| status | 含义 |
|---|---|
| `candidate` | 上游已有候选，等待人工决定 |
| `accepted` | 确认保留，必须写 `reason` |
| `extend` | 上游模块已启用，本地只是 override |
| `pass` / `fail` / `unknown` / `loose` / `skipped` | runner 产出，不写在 inventory |

新增实现时：

1. 在 `inventory.nix` 加一条，填 `kind` / `track` / `subject` / `source` / `status`。
2. `accepted` 必须写 `reason`。
3. service 填 `units`；config-file 填 `paths`。
4. 跑 `task nu:test`（nix-unit 另由 CI 跑）。

## B2 schema

- schema URL 写在 inventory 的 `schema.url`，不 pin。
- 运行时 fetch；失败 → `unknown`，不当作 pass。
- 只有 `additionalProperties: false` 的 schema 才把未知键报为 finding；否则标 `loose`。
- 无 schema → fallback `probe`；无 probe → `unknown`。

## D2 probe

- `probe.cmd` / `probe.expect` / `probe.where`。
- `where = "ci"`：CI 沙箱可跑（如 pnpm）。
- `where = "host"`：CI 标 `skipped`，由 `task nix:drift:probe` 在 host 补。

## 盲区

- B3（功能生命周期，如 Atuin AI）没有自动检测；schema 滞后时接受漏报。
- A 类不覆盖 flake-provided modules。
- guard 只抓字面量定义；helper/动态名会漏。
- sm track 只登记，不审计上游模块。
