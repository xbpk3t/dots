---
description: Rules for the global Taskfile and its Nushell helpers
applyTo: "taskfile/**"
---

# taskfile

## what

- `taskfile` 经 `home.file` 链接到 `~/taskfile`，用户通过 `task -g <task>` 调用；task 名、alias、输出格式是跨机稳定接口。
- 调试/验证用 `task -t taskfile/Taskfile.yml <task>` 执行。

## rules

### must

- 修改 taskfile 内容后，必须开 sub-agent 跑 skill `taskfile-optimize`，保证 taskfile 始终符合最佳实践。
- 修改 nushell 内容后，必须开 sub-agent 跑 `zzz` skill 的 `nushell` prompt (`/zzz nushell`)，保证 nushell 符合最佳实践。
- 修改 taskfile 后，必须`task -t taskfile/Taskfile.yml <task>` 跑一个真实小用例（不只 dry-run 或子 Taskfile）；入口/环境失败要报告或修复，不能静默换入口绕过。i
- 必须保证所有可复用 nushell 都在 `taskfile/.nu`，以保证可维护性。
- 改 public task 名、alias，或删除 public task 前，先用 rg 搜全仓引用，范围包括 CI workflow、pre-commit、prek、shell alias 和 Nix home 配置，并确认跨机的调用方和 `task -g` 调用方。用户要求合并或降级时，把旧 public task 改成 `internal: true` 或直接删除，不自行保留兼容层。
- 只被一个任务调用的单命令 internal task 直接写进调用方，不单独拆 task。命令被多处调用时才保留独立 task。internal task 名用扁平的 `_name`，不用 `_ns:task`。public task 名沿用上游 CLI 的名称和含义，desc 和 summary 要写清它做什么、依赖哪些工具、耗时和参数。
