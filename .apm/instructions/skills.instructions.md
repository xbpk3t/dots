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

### must not

- 不要手改 `~/.claude/skills`、`~/.codex/skills` 以及 Dim plugin 生成的链接。
