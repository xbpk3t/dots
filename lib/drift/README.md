# lib/drift

本地声明式实现与上游能力之间的生命周期审计。

- **事实源**：`inventory.nix`（手工维护，按 implementation 一条）。
- **Nix 侧**：`detectors/*.nix`（纯 eval，nix-unit 测试）。
- **runner**：`.taskfile/.nu/drift/main.nu`（Nushell，复用 `.taskfile/.nu/base`）。
- **CI**：`.github/workflows/maintenance.yml`（schedule，drift / drift-guard 均为周期 job）。

## 快速使用

```bash
task nix:drift          # 静态 + CI 可跑的 probe
task nix:drift:probe    # host-local probe
task nix:drift:guard    # PR advisory guard
```

Task 自带 `nix shell`，工具版本跟随 `flake.lock`。

**唯一交付物**：`.drift/drift.md`。三种模式写同一个路径，模式写在报告头。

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

- `source` 可以是普通文件，也可以是返回字符串的 `.nix`；`config-text` 负责渲染。
- schema URL 写在 inventory 的 `schema.url`，不 pin。
- 运行时 fetch；失败 → `unknown`，不当作 pass。
- 只有 `additionalProperties: false` 的 schema 才把未知键报为 finding；否则标 `loose`。
- 无 schema → fallback `probe`；无 probe → `unknown`。
- 校验器默认 `check-jsonschema`；缺失 → `unknown`。

pnpm 的配置在 `home/base/langs/pnpm.nix`，用 `pkgs.formats.yaml` 生成
（`programs.pnpm` 没有 config 选项，配置文件仍由该模块写）。模块函数无法被
`config-text` 直接渲染，所以 pnpm 不再登记 schema/probe，只在 A 类保留
`accepted` 记录。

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
- inventory 目前只有 CI probe；host-local 条目按需再加（`where = "host"`）。

## 待人工验证

以下迁移已落地但需在真机确认一次（2026-12-14 的 agent dry-run 遗留）：

- restic 迁到 `services.restic.backups.agt` 后，旧 timer 是否清理干净、跑通一次真实 backup。
- pnpm 迁到 `programs.pnpm` 后的 Darwin 路径。

## ADR

新增 `lib/drift` 与新 workflow 属于架构改动；按 `AGENTS.md` 在 docs repo 补 record
（`dots adr --from-path lib/drift` 与 `.github/workflows/maintenance.yml`）。
