---
description: Rules for local agent skills
applyTo: "home/base/ai/skills/**"
---

# AI skills

## rules

### must

- 新增本地 skill = `home/base/ai/skills/<name>/SKILL.md`，ASN `enableAll = true` 自动分发到 `~/.claude/skills`、`~/.codex/skills`。
- Dim plugin 直接打包 `home/base/ai/skills/`。
- zzz prompt 源在 `home/base/ai/skills/zzz/references/`：新增/修改按 `references/write-prpt.md` 契约，改完跑 `task -g skx:check DIR=home/base/ai/skills/zzz/references`。
- 第三方 skills 走 APM：只对本仓有用的写根 `apm.yml`；跨项目通用的写 `home/base/ai/apm.yml`（→ `~/.apm/apm.yml`，rebuild 后 `apm install -g`）；接入前先在 `/tmp` 实测 `apm install` 落盘布局。

### must not

- 不要手改 `~/.claude/skills`、`~/.codex/skills` 以及 Dim plugin 生成的链接。
