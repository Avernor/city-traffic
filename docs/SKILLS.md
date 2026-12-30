# Skill inventory

Versions and hashes are pinned in `skills-lock.json`. Licences: [LICENSES.md](../.claude/skills/LICENSES.md).

## Installed third-party skills

| Skill | Source | Use it for |
| :- | :- | :- |
| `ponytail` | DietrichGebert/ponytail v5.4.0 | Mandatory. All coding and design work |
| `ponytail-review` | same | Reviewing a change for correctness, risk and bloat |
| `ponytail-audit` | same | Auditing the whole repository |
| `ponytail-debt` | same | Listing the shortcuts left in the code |
| `find-skills` | vercel-labs/skills v1.13.1 | Mandatory. Finding a skill before substantial work |
| `systematic-debugging` | obra/superpowers 522986d | Any bug or test failure, before proposing a fix |

## Built into Claude Code (do not duplicate)
`/code-review`, `/security-review` and `/simplify`. `/run` launches the app once there is one.

## Written here
`agent-protocol` (preloaded into every subagent), `session-start`, `plan-feature`, `delegate-task`, `review-change`, `verify-change`, `audit-architecture`, `investigate-bug`, `perf-check`, `integrate-task`, `update-docs`, `session-end`.

## Looked at, not installed

| Candidate | Why not yet |
| :- | :- |
| `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0) | Has skills for Godot, Unity, Phaser, PixiJS, three.js and others, and for performance, input and UI. Install only the ones for the chosen engine |
| The rest of `obra/superpowers` | Its planning, worktree and review skills overlap with the workflows here |

## Adding one
Use `find-skills`, read the source, get approval, then install at a pinned commit and update this file:
`DISABLE_TELEMETRY=1 npx -y skills@1.13.1 add "https://github.com/OWNER/REPO#COMMIT" -s NAME -a claude-code --copy`

Searching needs access to `skills.sh`. If it is blocked, say so and read candidate repositories on GitHub instead.
