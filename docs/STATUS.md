# Status

Snapshot of 2026-12-30.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Architecture, simulation model and win rules are approved: decisions [0002](decisions/0002-engine-and-language.md), [0003](decisions/0003-traffic-simulation-model.md) and [0004](decisions/0004-congestion-and-victory.md).
- No game code exists.

## Verification
`node scripts/verify.mjs` passes on Linux. CI runs it on Linux and Windows. The nine project checks (format, lint, tests, build and so on) are UNVERIFIED because there is no code to check.

## Not verified
- The Claude Code hooks were tested as programs, and the role agents were seen to load in a fresh session, but no signed-in session has run with both. Check this at the first session on the Product Owner's PC.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.

## Next
1. Start [TASK-002](tasks/TASK-002-traffic-core.md), the traffic core. Order and dependencies: [ROADMAP.md](ROADMAP.md).
2. With the first game code, set the real commands in `verify.config.json`. The `architecture` check must prove that the C++ core does not reference Godot. `verify` fails until this is done.
