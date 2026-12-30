---
name: integrate-task
description: Merge reviewed and verified task branches safely. Use when a task has passed review and verification.
argument-hint: "[TASK-NNN or branches]"
---

Integrate: $ARGUMENTS

1. Stop unless Results names the reviewed commit, the review verdict and the verification, and the branch has not moved since.
2. Save uncommitted work first. Never discard it.
3. Merge one branch at a time in dependency order: `git merge --no-ff BRANCH`.
4. On a conflict, read both task files and keep both intentions. If they contradict each other, `git merge --abort` and decide which contract changes. Conflict fixes with real logic get reviewed again.
5. Run `node scripts/verify.mjs` after every merge. If it fails, fix it before the next merge, or undo it with `git revert -m 1`.
6. Set the task to `done` and run `/update-docs`. Remove the worktree with `git worktree remove`, without `--force`.
7. Push normally or open a pull request, as the Product Owner prefers. Never force-push.
