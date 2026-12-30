---
id: TASK-006
status: done
owner: thread "Build road editing tools"
---
# TASK-006: Road editing with cost and undo

## Objective
The player changes the roads by touch, sees the price first, and can undo everything, while the traffic keeps running (roadmap milestone 5).

## Context
Prototype tools approved in [VISION.md](../VISION.md): build a road, demolish, one or two lanes per direction, signal or give way. Undo is free, because the budget limits the finished design ([0004](../decisions/0004-congestion-and-victory.md)). The road drawing trial of [TASK-003](TASK-003-phone-trials.md) scored 10 out of 10 for joining roads; its snapping distance is reused.

## Scope
- `core/src/editing`: a plan for each of the four commands, with its validity, reason and cost, then commit, undo and redo.
- A road drawn across others joins them with junctions, because roads that cross without one ignore each other. Its ends snap to junctions and roads.
- `Traffic` takes over changed roads while cars are driving. Cars keep their place where their road still exists and find a new way. Those that lose their road, their way or the space they stood on are counted as stranded.
- App: four tools, preview with cost, confirm and cancel, undo and redo, total cost, and a warning when a route is cut off.

## Non-goals
Budgets and difficulty levels, build area, the rush-hour test in the app and final prices (milestone 6). Curved and one-way roads, bridges, speed limits (milestone 8). Saving designs.

## Constraints
- Rules in [ARCHITECTURE.md](../ARCHITECTURE.md): the network changes only through a command, and the core stays repeatable.
- The first nodes of a design are those of the original, in the same order, as `rushHourTest` expects.
- Roads that lead off the map stay, so that every demand point always has exactly one road.

## Dependencies
Milestones 1 and 2 (done). Built on TASK-004, which owns the rest of `core/`.

## Files
`core/src/editing.*`, `core/src/geometry.hpp` (moved out of `network`), a shortcut in `Network::findConflicts`, `core/tests/watched.hpp` (moved out of `tests.cpp`), `core/tests/editing_tests.cpp`, `Traffic::changeRoads`, `app/`, this file. At the end, its own lines in the other documents.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-export`.

## Acceptance criteria
- [x] Undo restores the exact network and cost, and redo the exact change, after every one of thousands of random edits
- [x] Random edits never leave a network that does not build, and never break a rule of traffic that is running on it
- [x] Every car on a demolished road is counted as stranded, and cars that planned to use it take another way or are counted as stranded. Trips always add up
- [x] An edit far away changes nothing for a car: same place, speed and way, as long as roads still lead along it
- [x] Costs match values worked out by hand, and an undone or demolished new road costs nothing
- [x] A refused edit changes nothing and says why
- [x] A design made with the editor can be given to the rush-hour test
- [x] All four tools, cancel, undo and redo work by touch in the app (headless test)
- [x] On the largest map a preview takes 50 ms or less and a change 100 ms or less. Phone readings count, PC readings are only a hint
- [x] The Product Owner has edited roads on the reference phone and says what works and what does not

## Verification
`node scripts/verify.mjs`, an independent review of the diff, and a trial on the phone.

## Deliverables
Pull request, the app file for the Product Owner, recorded results.

## Results
Review: PASSED on 798e727, by an agent that did not write it. A first review of b73a764 found five faults, all fixed. The second found three weak tests, strengthened afterwards; the reviewed product code is unchanged since.
Verification: PASSED. `verify` passes on Linux with the Godot tests, CI passes on x86, ARM and Windows, and the phone trial below passed.

### Phone trial, 2026-12-30, app 0.2
Run by the Product Owner on the reference phone, a moto g86 power 5G with its screen at 60 Hz. Their opinion: "The starting controls are fine". One-way and curved roads are expected later (milestone 8).

| Changing roads in the city | Time | Budget |
| :- | -: | -: |
| Preview | 13.8 ms | 50 ms |
| Build and show | 68.8 ms | 100 ms |

Everything else stayed within budget, with the same results as on the PC on all three maps. With 1,567 cars a step took 0.230 ms and 99% of frames 17.6 ms.
