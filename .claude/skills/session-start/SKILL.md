---
name: session-start
description: Start or resume a development session on this repository. Use at the beginning of a session, or when asked where things stand or to continue interrupted work.
---

1. Read `.claude/agents/technical-lead.md` and `docs/STATUS.md`.
2. Run `node scripts/setup.mjs`. Report any missing tool with the fix it prints.
3. Run `rtk git status`, `rtk git log -5 --oneline`, `git worktree list` and `git branch`. Leave uncommitted changes alone and mention them.
4. Open only the files in `docs/tasks/` whose status is `in-progress`, `review` or `blocked`. If Git and a task file disagree, trust Git and correct the file.
5. Tell the Product Owner in a few lines: where things stand, what is blocked, and the next step you recommend.
