# Status

Snapshot of 2026-12-30.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Architecture, simulation model and win rules are approved: decisions [0002](decisions/0002-engine-and-language.md), [0003](decisions/0003-traffic-simulation-model.md) and [0004](decisions/0004-congestion-and-victory.md).
- The traffic core of milestone 2 is in [core/](../core/README.md), with its checks in `verify.config.json`. State: [TASK-002](tasks/TASK-002-traffic-core.md). Nothing is visible on screen yet.

## Verification
`node scripts/verify.mjs` passes on Linux. CI runs it on Linux (x86 and ARM) and Windows. Format and lint of the core run on Linux only.

## Not verified
- The Claude Code hooks were tested as programs, but not yet inside a signed-in session. Check this at the first session on the Product Owner's PC. The role agents do work, with their skills preloaded.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.
- CI stays green when a check exits with 77 (could not run). Until CI installs Godot, a green tick does not cover the Godot tests; read the `verify` output.

## Next
1. Finish [TASK-002](tasks/TASK-002-traffic-core.md) and [TASK-003](tasks/TASK-003-phone-trials.md). Order and dependencies: [ROADMAP.md](ROADMAP.md).
2. Milestone 3: the congestion formula and the rush-hour test.
