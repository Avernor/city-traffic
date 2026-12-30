---
name: review-change
description: Get an independent review of a branch or task. Use when an implementer reports finished, or before merging any substantial change.
argument-hint: "[branch or TASK-NNN]"
---

Change: $ARGUMENTS

1. Start a fresh `reviewer` with the base commit, the branch and the task file. Do not pass on the author's conclusions.
2. For input handling, saved data, network or permissions, also run `/security-review`.
3. Check each finding yourself before acting on it.
4. Send confirmed problems back to an `implementer`, then have the corrected diff reviewed again.
5. Record the verdict and the reviewed commit in the task's Results.

For a small change with no task file, `/code-review` is enough.
