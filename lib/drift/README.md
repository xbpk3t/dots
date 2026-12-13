# lib/drift

本地声明式实现与上游能力之间的生命周期审计。

- **事实源**：`inventory.nix`（手工维护，按 implementation 一条）。
- **Nix 侧**：`detectors/*.nix`（纯 eval，nix-unit 测试）。
- **runner**：`.taskfile/.nu/drift/main.nu`（Nushell，复用 `.taskfile/.nu/base`）。
- **CI**：`.github/workflows/drift.yml`（schedule）与 `drift-guard.yml`（PR）。

## 快速使用

```bash
task nix:drift          # CI 模式：静态 + Linux 沙箱 probe
task nix:drift:probe    # host-local probe
task nix:drift:guard    # PR advisory guard
```

`nix:drift` 需要 `check-jsonschema`；本地可这样跑：

```bash
nix shell --inputs-from . nixpkgs#nushell nixpkgs#check-jsonschema \
  nixpkgs#pnpm nixpkgs#ripgrep nixpkgs#curl -c task nix:drift
```

报告写到 `.drift/drift.md`。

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
4. 跑 `nu .taskfile/.nu/test.nu`；nix-unit 由 CI 跑。

## A/B/C/D 分工

| 类别 | detector | 说明 |
|---|---|---|
| A | `upstream.nu` + `guard.nu` | 本地 unit × 上游 option/module；未登记字面量 guard |
| B2 | `schema.nu` | SchemaStore / 官方 schema 校验配置内容 |
| B1 | `ownership.nu` | 声明 path vs 预期 path |
| C | `detectors/package-absorption.nix` | `passthru.absentFromNixpkgs` 收编检测 |
| D1 | `ownership.nu` | 重复 path / unit |
| D2 | `probe.nu` | 跑 app 命令，断言配置真的被读到 |

## B2 schema

- schema URL 写在 inventory 的 `schema.url`，不 pin。
- 运行时 fetch；失败 → `unknown`，不当作 pass。
- 只有 `additionalProperties: false` 的 schema 才把未知键报为 finding；否则标 `loose`。
- 无 schema → fallback `probe`；无 probe → `unknown`。
- 校验器默认 `check-jsonschema`；缺失 → `unknown`。

pnpm 的全局 `config.yaml` 使用 SchemaStore 的 `pnpm-workspace.json` 校验内容形状
（文件路径不同不影响内容校验）。

## D2 probe

- `probe.cmd` / `probe.expect` / `probe.where`。
- `where = "ci"`：CI 沙箱可跑（如 pnpm）。
- `where = "host"`：CI 标 `skipped`，由 `task nix:drift:probe` 在 host 补。

## CI 行为

- workflow 永远 success，除非 audit 自身崩了；finding 是数据。
- 三个出口：Job Summary、`drift-out/` artifact、rolling issue（label `config-drift`）。
- 报告只有 Markdown；`reportHash` 写在 MD 里，issue 按它去重。
- 报告按 A/B/C/D → coverage 分组；顶部有「需要动作」和「交给本地 agent / host」。
- host-required probe 在报告里标 `skipped`，agent/host 跑完后按同一 finding ID 合并。
- 不用 failure/neutral 表达 finding；issue 是通知通道。

## 盲区

- B3（功能生命周期，如 Atuin AI）没有自动检测；schema 滞后时接受漏报。
- A 类不覆盖 flake-provided modules。
- guard 只抓字面量定义；helper/动态名会漏。
- sm track 只登记，不审计上游模块。
- D3 运行时行为（service active / timer fired）不做。

## ADR

新增 `lib/drift` 与新 workflow 属于架构改动；按 `AGENTS.md` 在 docs repo 补 record
（`dots adr --from-path lib/drift` 与 `.github/workflows/drift.yml`）。
