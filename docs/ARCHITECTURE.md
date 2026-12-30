# Architecture

## Game
Not designed. No game code exists. The engine and language need an approved decision record first, and that depends on the answers in [VISION.md](VISION.md).

When the first subsystem exists, describe each here: responsibility, public interface, dependencies, owner of its data, and what must not depend on it. Then wire the `architecture` check in `verify.config.json`, so that the boundary is enforced and not only described.

## Development environment

| Part | Responsibility |
| :- | :- |
| `CLAUDE.md` | Rules every agent loads |
| `.claude/agents/` | Role definitions |
| `.claude/skills/` | Workflows written here, plus third-party skills pinned in `skills-lock.json` |
| `.claude/hooks/pre-bash.mjs` | Asks before destructive Git commands, then hands the command to RTK |
| `.claude/settings.json` | Hook wiring, permission rules, worktree base |
| `.githooks/` | `pre-commit` runs the fast checks, `pre-push` refuses history rewrites |
| `scripts/verify.mjs` | The one verification command, used by hooks, CI and agents |
| `verify.config.json` | The project's own format, lint, test and build commands |
| `.github/workflows/verify.yml` | Runs the same command on every push and pull request |

The tooling is plain Node.js with no packages to install. Why: [decision 0001](decisions/0001-development-environment.md).
