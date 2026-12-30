---
id: TASK-003
status: review
owner: phone trials thread
---
# TASK-003: Phone trials

## Objective
Find out on a real Android phone whether 1,000 vehicles run fast enough and whether drawing roads by finger feels good (roadmap milestone 1).

## Context
Decision [0002](../decisions/0002-engine-and-language.md) rests on server measurements and estimates. This is the first check on a phone.

## Scope
- A Godot 4.8 project that builds an installable Android test app with a C++ extension.
- Trial A: a stand-in vehicle-following loop in C++ and in GDScript, plus 500, 1,000 and 1,500 moving shapes. Shows step time, frame time and memory on screen.
- Trial B: draw straight roads by finger with snapping, a preview, pinch zoom and undo.

## Non-goals
Real traffic, junction rules, costs, art. Trial code is thrown away or rewritten; only the build setup is kept.

## Constraints
- Landscape only.
- Native code supports 16 KB memory pages. No secrets or signing keys in the repository.

## Dependencies
Decision 0002 (approved). The reference phone in [ROADMAP.md](../ROADMAP.md), and the Product Owner to install and try the app. Independent of TASK-002.

## Files
`app/`.

## Tools and skills
`ponytail`, `rtk`, `find-skills`. Godot skills once vetted and approved.

## Acceptance criteria
- [x] The app installs and starts on the Product Owner's phone
- [x] Step time, 95% and 99% frame time and memory are recorded there for each vehicle count, and compared with the budgets in [ROADMAP.md](../ROADMAP.md)
- [x] The Product Owner joins two roads first time in 8 of 10 tries
- [x] If a budget is missed, decisions 0002 and 0003 go back to the Product Owner with options

## Verification
Readings from the phone. Results from a PC or emulator do not count as passed.

## Deliverables
Pull request with the build setup, the test app file for the Product Owner, and recorded results.

## Results
Review: two rounds, at a3b67e5 and 5598c71. The second found nothing that blocks a trial, and its three smaller points are fixed.
Verification: PARTIAL. The headless tests pass on Linux, and the speed test ran on the Product Owner's phone. So did the joining test.

### Speed test, 2026-12-30, app version 1
The phone reports itself as "moto g86 power 5G", with the screen at 60 Hz.

| Vehicles | Step in C++ | Step in GDScript | Frame at 60 fps: 95% / 99% / worst | Frame uncapped: 95% / 99% / worst | Process memory |
| :- | :- | :- | :- | :- | :- |
| 500 | 0.0045 ms | 0.198 ms | 17.1 / 17.5 / 17.7 ms | 18.2 / 18.8 / 19.3 ms | 160 to 162 MB |
| 1,000 | 0.0090 ms | 0.401 ms | 17.2 / 17.5 / 17.7 ms | 18.2 / 19.1 / 21.3 ms | 160 to 162 MB |
| 1,500 | 0.0135 ms | 0.593 ms | 18.3 / 20.4 / 21.5 ms | 18.3 / 19.1 / 20.8 ms | 160 MB |

12,000 steps with 1,000 vehicles took 0.11 s in C++, with exactly the same result as on x86.

- **Step, rush-hour test and 99% frame time:** within budget, for this simplified loop. With the factor of 4 that decision 0002 assumes for the full simulation, C++ would take about 0.04 ms a step and 0.4 s for 12,000 steps. GDScript would take about 19 s.
- **95% frame time:** within budget. It was over the first limit of 16.7 ms in every run, but no refresh was skipped: that would take about 33 ms, and the worst frame took 21.5 ms. A 60 Hz screen shows a frame every 16.67 ms, so normal timing variation broke that limit. The Product Owner changed it to 25 ms on 2026-12-30, which counts skipped refreshes.
- **Memory:** within budget, but graphics memory may not be included.
- **Not shown:** spare capacity. The screen stayed at 60 Hz, so the uncapped runs could not go faster.

### Road drawing, 2026-12-30
The Product Owner joined the two roads in 10 of 10 tries. Drawing "felt ok", and is to become smoother and prettier later.

No budget is missed for the simplified loop, so decisions 0002 and 0003 stand. The full traffic core still has to meet the step budget itself.
