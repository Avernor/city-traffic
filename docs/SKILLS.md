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
| `godot-gdscript` | gamedev-skills/awesome-gamedev-agent-skills 87a50af | Writing GDScript for Godot 4.8. Has a script that checks every file compiles |
| `godot-gdscript-headless-testing` | same | Godot tests from the command line and in CI |
| `godot-export` | same | Building for Android and desktop |
| `performance-optimization` | same | Frame-time work. Has a script that measures frames in Godot |

The Godot skills refer to others, such as `game-ui-ux`, that are not installed. They were read in full before installing; their scripts read the project and use no network.

## Built into Claude Code (do not duplicate)
`/code-review`, `/security-review` and `/simplify`. `/run` launches the app once there is one.

## Written here
`agent-protocol` (preloaded into every subagent), `session-start`, `plan-feature`, `delegate-task`, `review-change`, `verify-change`, `audit-architecture`, `investigate-bug`, `perf-check`, `integrate-task`, `update-docs`, `session-end`.

## Looked at, not installed

| Candidate | Why not yet |
| :- | :- |
| `input-systems` (same Godot collection) | About keyboards, gamepads and key rebinding, with a few lines on touch. The game is touch-first |
| `game-ui-ux`, `procedural-gen`, `godot-ui-control` (same collection) | Not read yet. Look again when that work starts |
| `modern-cpp` (trailofbits/skills) | Main file read. It favours the newest C++ features, which Android's compiler may lack, and its CC BY-SA licence asks for more than ours do |
| `gdextension` (jame581/godotprompter) | Not read yet. Look at it when the C++ core is connected to Godot |
| `godot-platform-mobile` (thedivergentai/game-dev-agentic-skills) | Not read yet. Look at it when touch work starts |
| Traffic simulation, graph pathfinding | Searched on 2026-12-30. Nothing relevant with a trustworthy number of installs |
| The rest of `obra/superpowers` | Its planning, worktree and review skills overlap with the workflows here |

## Adding one
Use `find-skills` and read the whole source. Get the Product Owner's approval if it runs scripts, uses the network or adds a dependency. Then install at a pinned commit and update this file:
`DISABLE_TELEMETRY=1 npx -y skills@1.13.1 add "https://github.com/OWNER/REPO#COMMIT" -s NAME -a claude-code --copy`

Searching: `DISABLE_TELEMETRY=1 npx -y skills@1.13.1 find WORDS`. In a cloud session put `NODE_USE_ENV_PROXY=1` in front, or the search fails. It needs access to `skills.sh`; if that is blocked, say so and read candidate repositories on GitHub instead.
