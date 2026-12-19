---
role: atom
desc: 用 backpass 对当前 repo 的 agent 会话做只读分析，产出可回写 AGENTS.md/APM instructions 的候选编辑
---

## task

### is

用 `backpass` 对当前 repo 关联的真实 agent 会话做一次只读 backward pass：对齐当前 `AGENTS.md` surface → 分析 → synthesis → 读 `proposal.json`，输出带证据的候选编辑报告，并给出到 `.apm/instructions/*.md` 的映射建议。

### is not

不是 deja 的 `retro`；不执行 `backpass apply`；不直接改 `AGENTS.md` 或 `.apm/instructions`；不 commit/push。

### input

- 目标：当前 repo/worktree。
- 窗口：默认 `30d`，可指定 `7d`/`30d`/`all`。
- 可选：`maxTranscripts`（默认 `all`）、`maxEdits`（默认 `10`）。

## rules

### must

1. `backpass` 不在 PATH 时提示用 `$HOME/.local/share/backpass-poc/bin` 或先安装；缺 `acpx` 同理。
2. 目标 surface 用当前 worktree 的 `AGENTS.md`：有 `.apm/instructions/` 时先 `apm compile` 生成，不拿其他 checkout 的旧生成物；无 APM 时用 repo 现有 `AGENTS.md`/`CLAUDE.md`。
3. 配置 pin 模型：`analysis: claude/sonnet`、`synthesis: claude/opus`、`timeoutSeconds: 900`、`jobs: 2`；慢时用 `--analysis-effort off`（走 one-shot `exec` 更稳）。
4. 只读：绝不执行 `backpass apply`；无 TTY/无 lavish-axi 时直接读 `.backpass/proposal.json`，不依赖 `apply --dry-run`。
5. 报告保留每条 edit 的 kind/title、staged hunk、evidence（polarity/source/quote）、transcript 数、gapId、deltaTokens、总预算。
6. 对每条 edit 找出 `.apm/instructions/*.md` 中对应源并检查是否已覆盖/重复，给出最小回写 diff 与落点；不能映射的明确标注。
7. 结束清理临时文件（临时 `.backpassrc.json`、临时生成的 `AGENTS.md`、`.backpass/` 或按用户要求保留 state），恢复工作区。

### must not

1. 不直接改生成物 `AGENTS.md`、`CLAUDE.md`、`.apm/instructions`。
2. 不把无跨 session 证据的 gap 或通用习惯（如“先列清单再执行”）提成规则。
3. 不隐瞒失败/超时/截断；不伪造计数或引用。

## workflow

### prepare

1. 检查 `git status`、`apm.yml`/`.apm/instructions`、`AGENTS.md`/`CLAUDE.md`。
2. 需要时 `apm compile` 生成当前 `AGENTS.md`；写临时 `.backpassrc.json`（memoryFiles/gen pins/timeout/jobs/discovery since）。
3. 确认 `backpass scan --since <window> --strict` 有 >=1 条关联 transcript，否则停。

### analyze

1. 运行 `backpass analyze --since <window> --max-transcripts <all|N> --jobs 2 --analysis-effort off`。
2. 记录 ok/failed 数与失败原因；单条失败不中断，全失败才停。

### propose

1. 运行 `backpass propose --since <window> --max-transcripts <all|N> --max-edits 10`。
2. 读取 `.backpass/proposal.json`，按 rules 输出候选。

### verify

1. 核对未执行 apply、未改 repo 跟踪文件；清理临时产物；复核提案中的命令/路径确实存在于仓库（如 `task nix:test`、`EVAL_HOST`、`apm.yml`）。

## output

**交付：** 对话中的 backpass 报告（统计 + 候选 edits + APM 源映射建议）。

### template

```markdown
## backpass <window>
- 语料：scanned <n> / analyzed ok <n> / failed <n> / folded <n> sessions
- 预算：<cur> -> <projected> / <cap> tok
- 候选（≤maxEdits）：
  1. [kind] <title> — <file/section> — evidence <n transcripts> — delta <tok>
     <find/replace 摘要 + quote 摘要>
- 观察：<低优先级 gap / 失败原因>
- 映射到 .apm/instructions：<逐条源文件/去重/建议 diff>
- 已执行：无（未 apply）；未改跟踪文件
```
