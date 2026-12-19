---
description: Rules for local agent skills
applyTo: "home/base/AI/skills/**"
---

# AI skills

## rules

### must

- 新增本地 skill = `home/base/AI/skills/<name>/SKILL.md`，ASN `enableAll = true` 自动分发到 `~/.claude/skills`、`~/.codex/skills`。
- Dim plugin 直接打包 `home/base/AI/skills/`。
- zzz prompt 源在 `home/base/AI/skills/zzz/references/`：新增/修改按 `references/write-prpt.md` 契约，改完跑 `skx check`。
- 第三方 skills 走 APM：只对本仓有用的写根 `apm.yml`；跨项目通用的写 `home/base/AI/apm.yml`（→ `~/.apm/apm.yml`，rebuild 后 `apm install -g`）；接入前先在 `/tmp` 实测 `apm install` 落盘布局。

### must not

- 不要手改 `~/.claude/skills`、`~/.codex/skills` 以及 Dim plugin 生成的链接。
