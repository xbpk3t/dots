---
role: atom
desc: 候选 nixpkgs 包的 NAR/Closure/Added 三围；只裁决是否可加入 dots
---

## task

### is

对一个或多个 nixpkgs 候选包调用 `task nix:pkgs:candidate`，读取 JSON 三围，按 `size-budgets.yaml` 给出「是否加入」的裁决。只判断大小；不判断 license/upstream/重复，不改配置、不安装、不改 budgets。

### is not

不是「该不该用这个工具」（repo / tools-eval）；不是已安装包的审计（`task nix:pkgs:size`）；不是 flake/NUR 包评估（只处理 nixpkgs attr）。

### input

- 一个或多个 nixpkgs attr（支持 `python3Packages.foo`）。
- 可选：目标 system；baseline profile（缺省自动探测）。

## rules

### must

1. 必须调用 task 取数；不得估算或凭印象。
2. 决策看 **Added**（marginal），不是 Closure；Closure 只做上下文。
3. 阈值读 `taskfile/nix/size-budgets.yaml` 的 `size-limit`；不得硬编码 300。
4. 先查 `deny`；命中直接 `skip`。
5. `Added <= limit` → `add`；`Added > limit` → `skip`。只有用户明确要求才 `add + allow`，并在 why 写明理由。
6. `Closure > limit` 但 `Added <= limit` → `add`；`budget_action: none`（post gate 已按独占 closure 判定，不再按 gross closure；独占 = 只被该包引用的 store path）。只有实测独占 > limit 时才 `budget_action: allow`，并在 why 写明理由。
7. `status` 不是 `ok` / `already_installed` → `unknown`，不给 add/skip；`not_found` 提示检查 nixpkgs revision 或改用 flake。
8. 多包对比时，每个包都对同一 baseline 算 Added，不把候选集合起来算。
9. 报告 baseline 路径；baseline 为空时 Added = Closure，必须注明。
10. gate 还会按平台检查并集 closure（`union-limit-<platform>`）并报告共享 store path top10；共享 runtime 超限不能靠单包 allow 解决。

### must not

1. 不安装、不 build、不写配置、不改 budgets。
2. 不把 NAR/Closure 当决策指标。
3. 不在 `unknown` 时猜。

## workflow

### gate

**gate:** `task --list-all | grep -q nix:pkgs:candidate`；不可用则停止，提示先落地 task。

1. 确认在 dots 仓库根目录；读 `size-budgets.yaml` 的 `size-limit`、`union-limit-*`、`deny`、`allow`。

### measure

1. 调 `task nix:pkgs:candidate PKGS="<pkgs>" [SYSTEM=<system>] [PROFILE=<profile>]`。
2. 读 JSON；记录每个包的 `nar_bytes`、`closure_bytes`、`added_bytes`、`status`、`source`、baseline。

### judge

1. 换算 MiB（`bytes / 1048576`）。
2. 按 rules 判 `verdict` 和 `budget_action`。
3. 给出 why：主要引用 Added，必要时提 Closure/shared runtime。

### report

1. 按 output 输出；不贴原始 JSON。

## output

**交付：** 每个候选包一条「是否加入」的裁决。

### template

```markdown
## <package>
- verdict: add | skip | unknown
- budget_action: none | allow
- nar: <MiB>
- closure: <MiB>
- added: <MiB>
- baseline: <path>（<N> paths）
- why: <一句>
- next: <加入 / allow + 注释 / nix run 按需 / 换包 / 先本地 build>
```

### hint

- **If:** `verdict: add` 且 `budget_action: allow` → **Then:** 在 `size-budgets.yaml` 加 allow 注释，再跑 `task nix:pkgs:size`。
- **If:** `verdict: skip` 但确实要用 → **Then:** 考虑 `nix run nixpkgs#<pkg>` 按需，或换更轻的替代。
