# City Traffic

A traffic management game. The Product Owner approved Godot 4.8 with a separate C++ traffic core that must not reference Godot. Rules, budgets and prototype scope are still being agreed: see `docs/VISION.md` and `docs/decisions/`.

The repository is the source of truth, not past conversations. Never commit secrets or personal details.

## Roles
- The Product Owner decides product vision and major architecture.
- The main session is the Technical Lead: follow `.claude/agents/technical-lead.md`. Start with `/session-start`, finish with `/session-end`.
- Subagents follow their own file in `.claude/agents/` and the `agent-protocol` skill.

## Mandatory tools (every agent, every session)
- **Ponytail**: apply the `ponytail` skill to all coding, review and design work.
- **RTK**: prefix supported shell commands with `rtk` (`rtk git status`, `rtk grep`, `rtk test <cmd>`). A hook does this automatically where hooks run; project cloud threads do not run hooks, so type it there. When exact output matters (reviewing a full diff, a surprising result), use `rtk bypass <cmd>`.
- **Find Skills**: before substantial work, check `docs/SKILLS.md`, then use the `find-skills` skill if nothing fits. Read a skill's source first. The Technical Lead may install a well-sourced, text-only skill at a pinned commit; one that runs scripts, uses the network or adds a dependency needs the Product Owner's approval. Every install gets a row in `docs/SKILLS.md`.
- Never claim a tool is active without checking: `node scripts/setup.mjs` reports the real state and how to fix it.

## Commands
- `node scripts/setup.mjs`: enable the Git hooks and report tool status.
- `node scripts/verify.mjs`: every check. `--fast` is what the pre-commit hook runs.

## Working rules
- Small change: do it directly, verify, commit. Substantial change (new behaviour, several files, an interface or a dependency): `/plan-feature`, then a task file in `docs/tasks/`.
- A task is done only when its criteria are met, someone other than its author reviewed the real diff, and `verify` passes. Report each check as PASSED, FAILED, PARTIAL or UNVERIFIED. Never hide a failure.
- Major architecture choices need a decision record in `docs/decisions/` and the Product Owner's approval.
- Never force-push, hard-reset, delete branches or discard uncommitted work without the Product Owner's explicit approval. Never bypass hooks with `--no-verify`.

## Read only when relevant
`docs/STATUS.md` (current state, next steps) · `docs/ROADMAP.md` · `docs/ARCHITECTURE.md` · `docs/decisions/` · `docs/SKILLS.md`
