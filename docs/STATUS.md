# Status

Snapshot of 2026-12-30.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Architecture, simulation model and win rules are approved: decisions [0002](decisions/0002-engine-and-language.md), [0003](decisions/0003-traffic-simulation-model.md) and [0004](decisions/0004-congestion-and-victory.md).
- Milestone 1, the phone trials, is done: [results](tasks/TASK-003-phone-trials.md). `app/` holds that throwaway trial app. No real game code exists yet.

## Verification
`node scripts/verify.mjs` passes on Linux. CI runs it on Linux and Windows. The unit check runs the Godot tests of the trial app where Godot is installed. The other project checks are skipped until TASK-002 sets them.

## Not verified
- The Claude Code hooks were tested as programs, but not yet inside a signed-in session. Check this at the first session on the Product Owner's PC. The role agents do work, with their skills preloaded.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.
- CI stays green when a check exits with 77 (could not run). Until CI installs Godot, a green tick does not cover the Godot tests; read the `verify` output.

## Next
1. Start [TASK-002](tasks/TASK-002-traffic-core.md), the traffic core. Order and dependencies: [ROADMAP.md](ROADMAP.md).
2. With the first game code, set the real commands in `verify.config.json`. The `architecture` check must prove that the C++ core does not reference Godot. `verify` fails until this is done.
