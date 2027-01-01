# Status

Snapshot of 2027-01-01.

## State
- The development environment works. Trial task: [TASK-001](tasks/TASK-001-repository-hygiene.md).
- Architecture, simulation model and win rules are approved: decisions [0002](decisions/0002-engine-and-language.md), [0003](decisions/0003-traffic-simulation-model.md) and [0004](decisions/0004-congestion-and-victory.md).
- Milestone 1, the phone trials, is done: [results](tasks/TASK-003-phone-trials.md). Its trial app is replaced.
- The traffic core of milestone 2 is in [core/](../core/README.md). It is done: [results](tasks/TASK-002-traffic-core.md).
- Milestone 3, the congestion formula and the rush-hour test, is in the core too: [results](tasks/TASK-004-rush-hour-test.md).
- Milestone 4: [app/](../app/README.md) shows the real traffic. The reference phone met the measured performance budgets with 1,500 cars, with the same results as on the PC. The Product Owner accepted it. [TASK-005](tasks/TASK-005-traffic-on-screen.md)
- Milestone 5: roads can be changed in the app with four tools, cost, undo and redo, while the traffic runs. It is done, and within budget on the reference phone: [TASK-006](tasks/TASK-006-road-editing.md).
- Milestone 6: the first level can be played from start to win in the app. The Product Owner found it fun, but its controls and visuals not entertaining enough: [TASK-007](tasks/TASK-007-first-playable-junction.md).
- App 0.4 gave the first level a new look, sound, livelier controls and curved roads: [TASK-008](tasks/TASK-008-look-and-feel.md).
- On 2026-12-30 the Product Owner asked for the whole game to be finished without further input: at least 50 levels, all road tools, and a loop that is satisfying and exciting. So milestones 8 and 9 were built before the outside players of milestone 6 and the battery measurements of milestone 7: [TASK-009](tasks/TASK-009-levels-and-road-tools.md) (tools and levels), [TASK-010](tasks/TASK-010-whole-game-look.md) (look, sound, music), [decision 0005](decisions/0005-levels-and-road-tools.md).
- The City Traffic Test APK adds Straight and Curved drawing, a picker for the road types allowed on the map, and angles at joins in the preview. Free Play also has per-lane left, straight and right turn controls. The Product Owner reported better gameplay and road building. [TASK-011](tasks/TASK-011-road-drawing.md) · [TASK-012](tasks/TASK-012-lane-turns.md)
- The AdMob playtest adds an optional early hint after a failed rush-hour test and an occasional full-screen break after **Next level**. City Traffic Test 0.13 brings the campaign fixes to the same test app and uses Google's test ads. [TASK-013](tasks/TASK-013-rewarded-ad-placement.md)
- The 0.13 release branch closes the five reproduced shortcuts across Canal, Lane Drop, Ferry and Downtown, and replaces Harvest's hint with a widening design. Existing saved roads still load. [TASK-015](tasks/TASK-015-campaign-release-balance.md)
- The Google Play build command produces an API 36 ARM64 bundle for `org.citytraffic.game`. The local bundle uses a QA key and passed the archive, signature and 16 KB alignment checks. [TASK-014](tasks/TASK-014-google-play-bundle.md)

## Verification
CI runs `node scripts/verify.mjs` on Linux (x86 and ARM) and Windows. Format and lint cover the core on Linux. The Google Play release branch was verified in Cloud with Godot 4.8, CMake, SCons and the Clang 18 tools. The run had 14 passes, no failures and two configured skips. The updated playtest APK uses the same package and signing certificate as the prior City Traffic Test. Claude CLI configuration remains unverified.

App 0.10 passed every check in **Test this phone** on the reference moto g86 power 5G. It matched the PC checksums on Junction, Town and City and held 60 fps with 1,567 cars. [Phone test results](tasks/TASK-010-whole-game-look.md#phone-test-2026-12-31-app-010)

## Not verified
- The reference phone still needs to exercise the ad placements and the Free Play lane-turn editor. On-device sound, vibration and the **Before and after** view remain unverified. Battery drain at normal speed and performance on a cheaper phone are still open.
- Play upload signing, the internal-track install, store declarations, production ads and the closed test are pending. [Google Play release plan](ROADMAP.md#google-play-release-plan)
- The Claude Code hooks were tested as programs, but not yet inside a signed-in session. Check this at the first session on the Product Owner's PC. The role agents do work, with their skills preloaded.
- RTK on Windows.

## Known issues
- Project cloud threads do not run this repository's Claude Code hooks. The Git hooks and CI still apply there, after `node scripts/setup.mjs`.
- CI stays green when a check exits with 77 (could not run). Until CI installs Godot, a green tick does not cover the Godot tests; read the `verify` output.

## Next
1. Confirm the Play application ID and upload key. Prepare the store listing and privacy disclosures, then test the owner-signed bundle through Play's internal track. [Google Play release plan](ROADMAP.md#google-play-release-plan)
2. Try the rewarded hint and between-level test ads on the reference phone. Check that the free hint still appears on a second loss and that closing an interstitial opens the next level. [TASK-013](tasks/TASK-013-rewarded-ad-placement.md)
3. Recruit the closed test. Observe five new players trying the first jam unaided and see whether most want another go. [Google Play release plan](ROADMAP.md#google-play-release-plan)
4. Measure battery drain at normal speed and repeat the benchmark on a cheaper phone during the test. [Performance budgets](ROADMAP.md#performance-budgets-provisional-phone-readings-with-the-real-traffic-are-in-task-005)
