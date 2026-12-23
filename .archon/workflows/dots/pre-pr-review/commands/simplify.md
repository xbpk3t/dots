---
description: Apply accepted audit fixes and run the simplify skill on the unpushed range
---

Apply the `simplify` skill to the unpushed range `$prep.output...HEAD` (equivalent to `/simplify $prep.output...HEAD`), and also apply the accepted findings from the audit below.

Audit decisions:

$audit.output

Rules:

- Only change code for `fix` decisions and simplification opportunities inside `$prep.output...HEAD`. Do not touch `dismiss` or `ask` items.
- Do not commit, stage, or push. Leave the working tree changes for the final test and commit nodes.
- If there is nothing to fix or simplify, leave the working tree untouched.
