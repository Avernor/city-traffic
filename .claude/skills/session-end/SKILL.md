---
name: session-end
description: Close a development session so that a fresh one can resume without this conversation. Use when stopping work or handing over.
---

1. Run `node scripts/verify.mjs` and keep the result, failures included.
2. Make every task's status match reality. For unfinished work, write its branch, last commit and next step in the task file.
3. Rewrite `docs/STATUS.md`: state, verification result, blockers, known issues, next steps in order. It is a snapshot, not a diary.
4. Commit finished work in focused commits. Put unfinished work on its task branch, never on `main`.
5. Push without force, if the Product Owner has agreed to pushing. Name anything that exists only on this machine.
6. Tell the Product Owner what was done, what is unverified, and what needs their decision.
