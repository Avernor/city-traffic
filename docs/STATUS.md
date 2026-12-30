# Status

Snapshot of 2026-12-30.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Architecture, simulation model and win rules are approved: decisions [0002](decisions/0002-engine-and-language.md), [0003](decisions/0003-traffic-simulation-model.md) and [0004](decisions/0004-congestion-and-victory.md).
- Milestone 1, the phone trials, is done: [results](tasks/TASK-003-phone-trials.md). Its trial app is replaced.
- The traffic core of milestone 2 is in [core/](../core/README.md). It is done: [results](tasks/TASK-002-traffic-core.md).
- Milestone 3, the congestion formula and the rush-hour test, is in the core too: [results](tasks/TASK-004-rush-hour-test.md).
- Milestone 4: [app/](../app/README.md) shows the real traffic. All budgets are met on the reference phone with 1,500 cars, with the same results as on the PC. The Product Owner accepted it: [TASK-005](tasks/TASK-005-traffic-on-screen.md).
- Milestone 5: roads can be changed in the app with four tools, cost, undo and redo, while the traffic runs. It is done, and within budget on the reference phone: [TASK-006](tasks/TASK-006-road-editing.md).
- Milestone 6: the first level can be played from start to win in the app. The Product Owner found it fun, but its controls and visuals not entertaining enough: [TASK-007](tasks/TASK-007-first-playable-junction.md).
- The first level has a new look, sound, livelier controls and curved roads. Open: the reference phone, and the Product Owner's opinion: [TASK-008](tasks/TASK-008-look-and-feel.md).

## Verification
`node scripts/verify.mjs` passes on Linux. CI runs it on Linux (x86 and ARM) and Windows. Format and lint cover the core only, on Linux. The app check runs the Godot tests of the app where Godot is installed.

## Not verified
- The Claude Code hooks were tested as programs, but not yet inside a signed-in session. Check this at the first session on the Product Owner's PC. The role agents do work, with their skills preloaded.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.
- CI stays green when a check exits with 77 (could not run). Until CI installs Godot, a green tick does not cover the Godot tests; read the `verify` output.

## Next
1. The Product Owner plays app 0.4 and runs "Test this phone" in its menu, because the new look costs graphics time.
2. Then five new players try it, which the roadmap asks for before milestone 7: [ROADMAP.md](ROADMAP.md).
