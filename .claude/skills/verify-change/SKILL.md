---
name: verify-change
description: Verify a change objectively with checks, tests and builds. Use before claiming that something works or is done.
argument-hint: "[branch or TASK-NNN]"
---

Change: $ARGUMENTS

1. On the exact commit, run `node scripts/verify.mjs`.
2. If behaviour, a build or an integration must be exercised, start a `qa-engineer` with the acceptance criteria.
3. Record each criterion in the task's Results as PASSED, FAILED, PARTIAL or UNVERIFIED, with its evidence.
4. FAILED goes back to an `implementer`. UNVERIFIED is reported to the Product Owner, never rounded up to a pass.
