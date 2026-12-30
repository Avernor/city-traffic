# Architecture

## Game
Built so far: Network, Editing, Scenario, Traffic, and Measurement (without per-road statistics), in [core/](../core/README.md). Approved: [engine and language](decisions/0002-engine-and-language.md), [traffic model](decisions/0003-traffic-simulation-model.md), [congestion and winning](decisions/0004-congestion-and-victory.md), [levels and road tools](decisions/0005-levels-and-road-tools.md).

Two layers. The core is plain C++ and must not include, link or mention Godot. The app calls the core and never the other way round.

| Part | Layer | Owns | Must not |
| :- | :- | :- | :- |
| Network | core | Nodes, roads as point paths, lanes, junction control, and the lane connections and conflicts derived from them | Know about vehicles |
| Editing | core | Commands, validity, cost, undo history | Change the network except through a command |
| Scenario | core | The versioned data file: network, demand, allowed tools, water, budgets, target, buildings, required routes | Contain code |
| Traffic | core | Vehicles, routes, signals, entry queues, the clock | Read real time, or use unseeded randomness |
| Measurement | core | Congestion, win rules, per-road statistics | Change the simulation |
| App | Godot | Touch input, camera, drawing, screens, saving | Hold simulation state of its own |

Interface: the app sends edit commands and a number of steps to run. It reads vehicle positions and results as flat arrays. Built so far, in [app/](../app/README.md). The app keeps the last two drawn positions of each vehicle, only to smooth the picture.

`node core/check.mjs architecture` enforces that the core does not know Godot, uses no outside library and uses only repeatable maths.

Rules that keep results repeatable: fixed 0.2 s steps, fixed update order, one seeded generator owned by the core, only `+ - * /` and `sqrt` on doubles in simulation code, and no fused multiply-add.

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
