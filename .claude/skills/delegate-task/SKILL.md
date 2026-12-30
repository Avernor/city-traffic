---
name: delegate-task
description: Hand a ready task from docs/tasks to the right subagent. Use after planning, when a task is worth a separate agent.
argument-hint: "[TASK-NNN]"
---

Task: $ARGUMENTS

1. Do it yourself if explaining it would take longer than doing it.
2. Check the task file is complete (`node scripts/verify.mjs --fast`), its dependencies are done, and no running task owns the same files.
3. Commit the task file first: a worktree starts from the last commit and cannot see uncommitted work.
4. Set the status to `in-progress`, with the owner.
5. Start the agent with the contract's full text, the base commit, and a pointer to its agent file. Run independent tasks in parallel.
6. In a project cloud thread the role agents and automatic worktrees may be unavailable. Then use a `general-purpose` agent, tell it to read its file in `.claude/agents/` and the skills listed there, and give it a worktree you create: `git worktree add ../city-traffic-TASK-NNN -b task/NNN-slug`.
7. If the agent escalates, decide it, or ask the Product Owner. Record the answer in the task file.
8. When it reports, set the status to `review` and run `/review-change`. Its report is not proof.
