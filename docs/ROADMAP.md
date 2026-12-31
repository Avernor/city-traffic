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
