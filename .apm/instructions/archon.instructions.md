---
title: archon.instructions.md
applyTo: ".archon/"
---


## must

1. **bash 节点只写一行 `task -g <task>`**：多步逻辑进 taskfile，git 语义进 `Taskfile.git.yml`、sdlc 流程进 `Taskfile.sdlc.yml`，实现进 `scripts/*.nu` 且必须支持 `--dry-run`。理由：和 `github.instructions.md` 同一逻辑。
2. **节点契约**：跨节点数据只走 `$ARTIFACTS_DIR` 文件 + 该节点声明的 stdout（如 `prep` 只输出 `base_ref`）；不依赖 `~/.archon/` 全局副本。
3. **改动后验证**：`archon validate workflows <name>` + `archon workflow test <name>`；taskfile 侧先 `DRY_RUN=true` 再真实小用例。
