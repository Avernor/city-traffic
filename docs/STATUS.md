# Status

Snapshot of 2026-12-30.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Engine approved by the Product Owner: Godot 4.8 with a separate C++ traffic core. The architecture proposal is in pull request 1.
- No game code exists.

## Verification
`node scripts/verify.mjs` passes on Linux. CI runs it on Linux and Windows. The nine project checks (format, lint, tests, build and so on) are UNVERIFIED because there is no code to check.

## Not verified
- The Claude Code hooks were tested as programs, and the role agents were seen to load in a fresh session, but no signed-in session has run with both. Check this at the first session on the Product Owner's PC.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.

## Next
1. Agree the open decisions in pull request 1 and merge it.
2. With the first game code, set the real commands in `verify.config.json`. The `architecture` check must prove that the C++ core does not reference Godot. `verify` fails until this is done.
