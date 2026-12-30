---
id: TASK-005
status: done
owner: thread "Show real traffic on phone"
---
# TASK-005: Traffic on screen

## Objective
Show the real traffic core in the Godot app, and measure it on the reference phone (roadmap milestone 4).

## Context
The core is done ([TASK-002](TASK-002-traffic-core.md)). `app/` still holds the throwaway app of [TASK-003](TASK-003-phone-trials.md). The phone has only run a simplified loop, never the real traffic rules.

## Scope
- Link `core/` into the app unchanged, and read it through the public functions of `Traffic`.
- Draw roads, junctions, traffic lights and vehicles. Movement is smoothed between simulation steps, and lane changes slide sideways although the core does them in one step.
- One finger moves the map, two fingers zoom. Pause, simulation speeds, restart and a choice of maps. The two scenarios of the core, and a city that holds more than 1,000 vehicles.
- A test on the phone: simulation result compared with the PC, step time, rush-hour time, frame time and memory.
- Remove the trial screens. The road drawing trial stays in the history (e1c7660) for milestone 5.

## Non-goals
Road editing, budget, the congestion score, analysis tools, buildings, sound, final art. Changes in `core/`.

## Constraints
- The app holds no simulation state of its own ([ARCHITECTURE.md](../ARCHITECTURE.md)). What it keeps for smoothing is for drawing only.
- The expected result comes from the core built from the same commit, never from a number in the source, because milestone 3 changes the core at the same time.
- No signing key in the repository.

## Dependencies
Milestones 1 and 2 (done). The Product Owner runs the test on the phone.

## Files
`app/` and this file. At the end, its own lines in `docs/STATUS.md`, `docs/ROADMAP.md` and `docs/ARCHITECTURE.md`.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-export`, `performance-optimization`.

## Acceptance criteria
- [x] In the app, the core gives the same checksum as the command-line core built from the same commit (headless test)
- [x] No drawn vehicle jumps: between two steps, none moves sideways or forward more than its speed explains (headless test)
- [x] The light drawn for every turn is the light the core reports (headless test)
- [x] Moving, zooming, pause, speeds and map choice work by touch (headless test)
- [x] The app installs and starts on the reference phone
- [x] There, 1,000 real vehicles stay within the frame, step and memory budgets of [ROADMAP.md](../ROADMAP.md), and the checksum equals the PC's
- [x] The Product Owner finds the traffic believable and readable, or says what is not

## Verification
`node scripts/verify.mjs`, an independent review of the diff, and readings from the phone. Results from a PC do not count for the phone criteria.

## Deliverables
Pull request, the app file for the Product Owner, recorded results.

## Results
Review: PASSED on 6a786d1, by an agent that did not write it. A first review of 177ede0 asked for changes. The small changes of 0.1.1 had no separate review.
Verification: PASSED. `verify` passes on Linux with the Godot tests, and the Android app is built, signed and aligned for 16 KB pages. The phone test passed. The Product Owner's opinion: in 0.1 everything seemed to move smoothly, but it was too far away to see well. In 0.1.1 maps open closer, at a junction, and that was fine. That version also fixes cars and lights that stayed hidden after a change of map; seen in rendered pictures, because the headless tests cannot see it.

### Phone test, 2026-12-30, app 0.1
Run by the Product Owner on the reference phone, a moto g86 power 5G with its screen at 60 Hz. Everything is within budget.

| Map, 12,000 steps | Cars on average | Time (budget 5 s) | Same checksum as the PC |
| :- | -: | -: | :- |
| crossing | 107 | 0.24 s | yes |
| town | 65 | 0.32 s | yes |
| city | 1,241 | 1.75 s | yes |

| Cars in the city | Step (budget 0.4 ms) | Frame 95% / 99% / worst (budget 25 / 33 ms / none) | Process memory (budget 300 MB) |
| -: | -: | :- | -: |
| 1,050 | 0.172 ms | 17.1 / 17.4 / 18.1 ms | 163 MB |
| 1,557 | 0.205 ms | 17.1 / 17.7 / 18.2 ms | 164 MB |

Memory may not include graphics. The screen stayed at 60 Hz, so spare capacity is not shown.
