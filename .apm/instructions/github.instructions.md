---
description: Rules for .github workflows and linter configs
applyTo: ".github/**"
---

# .github

## what

- 主体三部分：`workflows`、`workspace`、`linters`。
- `workflows` 按 trigger timing 分三类：
  - 周期性 schedule：维护任务写 `maintenance.yml`。
  - PR trigger：保证 `pre-commit`、`flake-check` 通过，避免引入基础格式问题和 build 失败；另含 `tf-plan` 和 `nix-diff`。
  - main branch trigger：统一写 `main.yml`，保证 deploy 永远指向已验证的 main commit。
- `actions`：存放 `workflows` 复用的 actions，不是主体。
- `linters`：所有语言/工具 linter rules 的归一化整理（不仅列本 repo 需要的）。
- `workspace`：存放 CI actions 用到的配置文件。

## rules

### must

- workflow 改动后跑 actionlint（pre-commit hook，配置在 `.github/linters/actionlint.yaml`）。
- 最小权限：默认 `permissions: contents: read`，写权限只放必要 job。
- 复用 `workflow_call` / 已有 workflow 共享 step，不要复制一份 step 列表。
- 如有“复用 actions”，必须整合到 `actions` 里。

### must not

- `.github/linters/*` 是 linter 配置单一来源：改规则同步 `.pre-commit-config.yaml`。禁止在 workflow 里另装/另配 linter。
- 禁止 force-push `deploy` / `nixos-tested-*` 分支（只允许 fast-forward）。
