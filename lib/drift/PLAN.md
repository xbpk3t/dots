# drift — phase plan

> 每个 phase 对应一个 commit。实现完成后的状态如下。

## P0 — 契约与 inventory

- [x] `lib/drift/default.nix`：状态/kind/track 词表 + inventory 校验
- [x] `lib/drift/inventory.nix`：A/B/C/D 本地实现登记
- [x] `lib/drift/inventory-test.nix`：nix-unit 契约测试
- [x] 接入 `outputs/default.nix` 的 nixUnitSuites

## P1 — A 类（上游覆盖）

- [x] `.taskfile/.nu/drift/upstream.nu`：track → 上游源码 → option/unit rg
- [x] `.taskfile/.nu/drift/guard.nu`：字面量 unit/file 未登记提醒
- [x] `upstream-test.nu` / `guard-test.nu` fixture
- [x] 实测：pnpm accepted partial；restic/NixOS mihomo/sing-box/nezha extend；其余 none

## P2 — C 类（包收编）

- [x] `lib/drift/detectors/package-absorption.nix`（从 `tests/nixpkgs-absence.nix` 迁入）
- [x] 移除 `checks.nixpkgs-absence` 与 `tests/nixpkgs-absence.nix`
- [x] `package-absorption-test.nix`
- [x] runner 通过 `nix eval` 调用

## P3 — B2（schema）

- [x] `.taskfile/.nu/drift/schema.nu`：fetch + validate + fallback
- [x] schema 代码支持普通文件与返回字符串的 `.nix`；不 pin
- [x] `schema-test.nu`：valid/invalid/unknown
- [x] 失败语义：404/无 schema → probe；网络错误 → unknown
- [x] pnpm config 内联到 `pnpm.nix` 后不再登记 schema/probe（模块函数无法渲染）

## P4 — B1 / D1（静态路径与所有权）

- [x] `.taskfile/.nu/drift/ownership.nu`：重复 path/unit
- [x] `ownership-test.nu`
- [x] 平台/轨道隔离，避免跨平台误报

## P5 — D2（probe）

- [x] `.taskfile/.nu/drift/probe.nu`：probe 框架
- [x] 临时 HOME/XDG；`config-text` 渲染配置
- [x] `probe-test.nu`：正确 path pass / 错误 path fail
- [x] pnpm config 内联后不再登记 probe
- [x] host-only probe 标 `skipped`
- [ ] 目前 inventory 只有 CI probe；host-local 条目按需再加

## P6 — 报告与 CI

- [x] `.taskfile/.nu/drift/main.nu`：orchestrate + Markdown + reportHash
- [x] `.taskfile/nix/Taskfile.drift.yml`：`task nix:drift`
- [x] `.github/workflows/drift.yml`：schedule + artifact + rolling issue
- [x] `.github/workflows/drift-guard.yml`：PR advisory
- [x] Job Summary 包含 host-required 清单
- [x] 实测 CI 模式：17 findings，0 fail，0 unknown

## P7 — 文档

- [x] `lib/drift/README.md`：inventory/schema/probe 维护流程
- [x] `PLAN.md` checkbox 收尾
- [x] 记录 B3/unknown 盲区

## Agent dry-run（2026-12-14）

把生成的 `drift.md` 直接交给 sub-agent 执行，结果：

- MD 的 prompt 结构可用；agent 完成了逐条验证、上游证据读取、schema/probe 复现。
- 发现并已修复：
  - restic 的 `full` 是 unit 子串误匹配（`restic-backup` vs `restic-backups-${name}`），改为精确匹配后降为 `partial`。
  - `wslg` 实际是 NixOS module，inventory track 从 `hm` 修为 `nixos`。
  - C 类只报“已收编”，没展示未收编的本地包；现在输出 `C/absent`。
  - A/B/D finding 缺本地 `source` 路径；已补。
  - NixOS `nezha` wrapper 未登记；已补为 `extend`。
- 已落地：pnpm 改用 `programs.pnpm` + `pnpm.nix`（`formats.yaml` 生成）；restic 迁到 `services.restic.backups.agt`，补 rclone `PATH` 与 `sops-nix.service` 顺序。
- 仍需人工/宿主验证：restic 迁移后的旧 timer 清理与一次真实 backup、pnpm Darwin 路径、B3/D3。

## 明确不做

- D3 运行时行为
- B3 changelog 自动检测（schema 是唯一真相源）
- `nix flake check` / checks 集成
- 独立 flake / repo
