---
description: Apply accepted audit fixes and run the simplify skill on the unpushed range
---

Apply the `simplify` skill to the unpushed range `$INPUTS.base_ref...HEAD` (equivalent to `/simplify $INPUTS.base_ref...HEAD`), and also apply the accepted findings from the audit below.

Audit decisions:

$INPUTS.audit

Rules:

- Only change code for `fix` decisions and simplification opportunities inside `$INPUTS.base_ref...HEAD`. Do not touch `dismiss` or `ask` items.
- Do not commit, stage, or push. Leave the working tree changes for the final test and commit nodes.
- If there is nothing to fix or simplify, leave the working tree untouched.
