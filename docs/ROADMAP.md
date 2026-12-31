# Roadmap

Prototype scope and milestones 1 and 2 approved by the Product Owner on 2026-12-30. Current state: [STATUS.md](STATUS.md).

| # | Milestone | Needs | Done when |
| :- | :- | :- | :- |
| 0 | Proposal agreed, development environment ready | Product Owner | Decisions 0002 to 0004 approved, reference phone named (both done) |
| 1 | Phone trials: vehicle benchmark, finger road drawing | 0 | Simulation step and frame budgets below met, otherwise 0002 and 0003 return to the Product Owner; two roads joined first time in 8 of 10 tries |
| 2 | Traffic core without graphics, checks wired into `verify.config.json` | 0 | Behaviour checks pass; identical checksum on x86 and ARM in automated tests |
| 3 | Congestion formula and rush-hour test | 2 | Using scripted designs and a provisional target: every cheat in 0004 fails, and at least two different honest designs win |
| 4 | Traffic on screen | 1, 2 | 1,000 vehicles within the frame budget, and the same checksum as the PC, on the reference phone |
| 5 | Road editing with cost and undo | 1, 2 | Undo restores the exact network; random edits never break it; vehicles on a demolished road reroute or are reported as stranded |
| 6 | First playable prototype | 3, 4, 5 | Final target set from played designs; five new players improve the jam unaided, and most want another try |
| 7 | Performance and battery | 6 | All budgets met on the reference phone and one cheaper one |
| 8 | More tools: one-way roads (curved ones came early, with [TASK-008](tasks/TASK-008-look-and-feel.md)), turn lanes, signal timing, roundabouts, speed limits, ramps, bridges and tunnels | 6 | Each tool changes the best answer in at least one scenario; roundabout entry stays within 20% of the published curve |
| 9 | Scenarios and progression | 8 | Two wins on Hard per scenario, using different kinds of change |
| 10 | Art, sound, release | 7, 9 | Closed test and store checks passed |

1 and 2 can run in parallel, and so can 4 and 5. If 6 is not fun, rework the loop before 7.

The Android monetisation experiment uses Google's test ads to evaluate an optional early hint and an occasional break between levels. [TASK-013](tasks/TASK-013-rewarded-ad-placement.md)

## Google Play release plan

Keep the current 59-level campaign and Free Play as the launch scope. Start the bundle and campaign work in parallel so the first Play test can begin as soon as the account and listing are ready.

| Step | Work | Ready when |
| :- | :- | :- |
| 1. Prepare the Android bundle | Add a repeatable signed `.aab` build for `org.citytraffic.game`. Validate API 36 and 16 KB compatibility locally. Confirm the application ID in Play Console and use the developer's upload key for the submitted build. | The owner-signed bundle installs through Play's internal track, opens the first level, and saves and reloads progress. [TASK-014](tasks/TASK-014-google-play-bundle.md) |
| 2. Finish campaign balance | Reproduce and address the cheap wins in Canal, Lane Drop, Ferry and Downtown. Replace the Harvest hint. Verify that each revised level still has achievable solutions within budget. | The documented shortcuts no longer win and the intended solutions and hints pass the level checks. [TASK-015](tasks/TASK-015-campaign-release-balance.md) |
| 3. Prepare the listing and privacy disclosures | Verify the developer account. Prepare the icon, feature graphic, screenshots, descriptions, support contact, privacy policy, Data safety form, content rating, target audience and ads declarations. For live ads, configure production AdMob and applicable consent, and exercise the two placements on Android. | Console's store listing and App content sections are complete and match the build submitted. [Play App content](https://support.google.com/googleplay/android-developer/answer/9859455) · [AdMob consent](https://developers.google.com/admob/android/next-gen/privacy) |
| 4. Run the device and closed tests | Recruit testers while building. Observe five new players at the first jam without coaching. Test sound, vibration, lane turns, **Before and after**, and ad reward, dismissal and offline behavior. Benchmark a cheaper Android phone and measure battery drain for an hour at normal speed. Collect Play's pre-launch report and resolve release blockers. | Five new players improve the first jam unaided and most want another try. The reference and cheaper phone meet the budgets below. The Play account's closed-test and production-access requirements are satisfied. [Play testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465) |
| 5. Submit and launch | Submit the tested production bundle and final listing for Play review. Verify ads and policy status for the launch configuration. Use managed publishing if available to control when it goes live. | Google approves the release and the Product Owner approves going live. Monitor Android vitals and tester reports after launch. |

For eligible personal accounts created after November 13, 2023, plan for at least 12 testers to stay opted in continuously for 14 days before applying for production access. Check the actual account's requirements in Play Console. The five observed gameplay sessions can take place inside the same closed test. [Play testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465)

## Performance budgets (provisional; phone readings with the real traffic are in [TASK-005](tasks/TASK-005-traffic-on-screen.md))

Reference phone: Motorola moto g86 power 5G, with a [Dimensity 7300, 8 or 12 GB of memory and a 1220 × 2712, 120 Hz screen](https://www.yugatech.com/spec/moto-g86-5g-g86-power-5g/). The trial app ran at 60 Hz there. The budgets assume the game is capped at 60 frames a second to save battery.

| Area | Budget |
| :- | :- |
| Vehicles | 1,000 at once, 1,500 as a stretch |
| Simulation step | 0.4 ms or less on average at 1,000 vehicles, which the rush-hour test needs |
| Frame time | 95% within 25 ms (a longer frame means a skipped update on a 60 Hz screen), 99% within 33 ms, also in a jam |
| Rush-hour test | 5 s or less for up to 12,000 steps |
| Road editing | Preview within 50 ms, applied within 100 ms |
| Memory | 300 MB or less |
| Battery | 10% an hour or less at normal speed |

## Traffic behaviour checks (milestone 2)
- A green light discharges 1,500 to 2,000 vehicles an hour per lane.
- Side-road drivers wait for a gap of about 6 to 7 s.
- A blocked road queues back into the road behind it, then clears.
