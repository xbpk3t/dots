# drift — phase plan

> 每个 phase 对应一个 commit。此文件随实现更新 checkbox。

## P0 — 契约与 inventory

- [x] `lib/drift/default.nix`：状态/kind/track 词表 + inventory 校验
- [x] `lib/drift/inventory.nix`：A/B/C/D 本地实现登记
- [x] `lib/drift/inventory-test.nix`：nix-unit 契约测试
- [x] 接入 `outputs/default.nix` 的 nixUnitSuites

## P1 — A 类（上游覆盖）

- [ ] `.taskfile/.nu/drift/upstream.nu`：track → 上游源码 → option/unit rg
- [ ] `.taskfile/.nu/drift/guard.nu`：字面量 unit/file 未登记提醒
- [ ] `upstream-test.nu` / `guard-test.nu` fixture
- [ ] 预期：restic full；NixOS mihomo/sing-box extend；其余 none

## P2 — C 类（包收编）

- [ ] `lib/drift/detectors/package-absorption.nix`（从 `tests/nixpkgs-absence.nix` 迁入）
- [ ] 移除 `checks.nixpkgs-absence` 与 `tests/nixpkgs-absence.nix`
- [ ] `package-absorption-test.nix`
- [ ] runner 通过 `nix eval` 调用

## P3 — B2（schema）

- [ ] `.taskfile/.nu/drift/schema.nu`：fetch + validate + fallback
- [ ] pnpm 走 SchemaStore schema；不 pin
- [ ] `schema-test.nu`：valid/invalid/unknown
- [ ] 失败语义：404/无 schema → probe；网络错误 → unknown

## P4 — B1 / D1（静态路径与所有权）

- [ ] `.taskfile/.nu/drift/ownership.nu`：重复 path/unit
- [ ] `ownership-test.nu`
- [ ] 平台/轨道隔离，避免跨平台误报

## P5 — D2（probe）

- [ ] `.taskfile/.nu/drift/probe.nu`：pnpm probe
- [ ] 临时 HOME/XDG；断言 `minimum-release-age = 10080`
- [ ] `probe-test.nu`：正确 path pass / 错误 path fail
- [ ] host-only probe 标 `skipped`

## P6 — 报告与 CI

- [ ] `.taskfile/.nu/drift/main.nu`：orchestrate + JSON/MD + reportHash
- [ ] `.taskfile/nix/Taskfile.drift.yml`：`task nix:drift`
- [ ] `.github/workflows/drift.yml`：schedule + artifact + rolling issue
- [ ] `.github/workflows/drift-guard.yml`：PR advisory
- [ ] Job Summary 包含 host-required 清单

## P7 — 文档

- [ ] `lib/drift/README.md`：inventory/schema/probe 维护流程
- [ ] `PLAN.md` checkbox 收尾
- [ ] 记录 B3/unknown 盲区

## 明确不做

- D3 运行时行为
- B3 changelog 自动检测（schema 是唯一真相源）
- `nix flake check` / checks 集成
- 独立 flake / repo
