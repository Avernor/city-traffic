# Roadmap

Proposed on 2026-12-30, waiting for the Product Owner. Current state: [STATUS.md](STATUS.md).

| # | Milestone | Needs | Done when |
| :- | :- | :- | :- |
| 0 | Proposal agreed, development environment ready | Product Owner | Decisions 0002 to 0004 approved, reference phone named |
| 1 | Phone trials: vehicle benchmark, finger road drawing | 0 | Budgets below met or revised; two roads joined first time in 8 of 10 tries |
| 2 | Traffic core without graphics, checks wired into `verify.config.json` | 0 | Behaviour checks pass; identical checksum on PC and phone |
| 3 | Congestion formula and rush-hour test | 2 | Every cheat in 0004 fails; at least two honest designs win |
| 4 | Traffic on screen | 1, 2 | 1,000 vehicles within the frame budget on the reference phone |
| 5 | Road editing with cost and undo | 1, 2 | Undo restores the exact network; random edits never break it |
| 6 | First playable prototype | 3, 4, 5 | Five new players improve the jam unaided, and most want another try |
| 7 | Performance and battery | 6 | All budgets met on the reference phone and one cheaper one |
| 8 | More tools: one-way and curved roads, turn lanes, signal timing, roundabouts, speed limits, ramps, bridges and tunnels | 6 | Each tool changes the best answer in at least one scenario |
| 9 | Scenarios and progression | 8 | Two recorded wins on Hard per scenario |
| 10 | Art, sound, release | 7, 9 | Closed test and store checks passed |

1 and 2 can run in parallel, and so can 4 and 5. If 6 is not fun, rework the loop before 7.

## Performance budgets (provisional, not yet measured on a phone)

| Area | Budget |
| :- | :- |
| Vehicles | 1,000 at once, 1,500 as a stretch |
| Simulation step | 4 ms or less at 1,000 vehicles |
| Frame time | 95% within 16.7 ms, 99% within 33 ms, also in a jam |
| Rush-hour test | 5 s or less |
| Road editing | Preview within 50 ms, applied within 100 ms |
| Memory | 300 MB or less |
| Battery | 10% an hour or less at normal speed |

## Traffic behaviour checks (milestone 2)
- A green light discharges 1,500 to 2,000 vehicles an hour per lane.
- Single-lane roundabout entry falls as circulating traffic rises, within 20% of the published curve.
- Side-road drivers wait for a gap of about 6 to 7 s.
- A blocked road queues back into the road behind it, then clears.
- Vehicles on a demolished road reroute or are reported as stranded, never silently removed.
