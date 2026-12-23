---
description: Triage ocr review findings against the actual code
---

Read `~/.claude/skills/poteto-mode/references/bugbot-triage.md` and apply its decision rubric to the OCR review findings.

Context:

- Unpushed commit range: `$prep.output..HEAD`
- Intent (commit messages): `$ARTIFACTS_DIR/intent.md`
- Diff: `$ARTIFACTS_DIR/diff.patch`
- OCR findings JSON: `$ARTIFACTS_DIR/ocr.json`

Rules:

- Do not edit any repository files.
- Verify each OCR finding against the actual code and diff before judging it. Read the cited file/lines and surrounding code.
- Use the bugbot-triage rubric: `fix`, `dismiss`, or `ask`. Merge duplicate findings.
- `ask` is for novel high-risk, security, privacy, data, migration, concurrency, or ambiguous findings. Never auto-fix `ask`.
- For every finding, give the file, line/range, verdict, a concrete reason, and a short fix hint (empty string if dismiss/ask).
- If OCR found no comments, return an empty `decisions` array and a summary saying so.
- Return only the JSON object required by the node's output schema.
