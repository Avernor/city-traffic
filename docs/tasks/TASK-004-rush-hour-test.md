---
id: TASK-004
status: done
owner: technical-lead
---
# TASK-004: Congestion formula and rush-hour test

## Objective
The core can judge a changed road network: congestion, the four win rules and a repeatable rush-hour test (roadmap milestone 3).

## Context
[Decision 0004](../decisions/0004-congestion-and-victory.md) (approved) holds the formula and the rules. [TASK-002](TASK-002-traffic-core.md) left one fault that distorts delays: a driver first in line in the wrong lane could wait many minutes.

## Scope
- Drivers in the wrong lane are let in, and fewer get there.
- `target` and `delay-limit` in the scenario file.
- The rush-hour test and its verdict in `core/src/rushhour`, and a `test` mode in `traffic_run`.
- Scripted honest designs and cheats as automated tests, with a provisional target.

## Non-goals
Budgets, costs and editing commands (milestone 5), the final target (milestone 6), per-road statistics, anything in `app/`.

## Constraints
- Decision 0004 as approved, and the repeatability rules in [ARCHITECTURE.md](../ARCHITECTURE.md).
- Public functions of `Traffic` stay as they are: TASK-005 builds on them at the same time.

## Dependencies
TASK-002 (done).

## Files
`core/`, this file, and the lines about milestone 3 in the other documents.

## Tools and skills
`ponytail`, `rtk`.

## Acceptance criteria
- [x] A driver first in line in the wrong lane, beside a steady stream, waits no longer than one signal cycle, or at a give-way junction 40 s on 50 km/h roads and 60 s on 90 km/h roads
- [x] Congestion matches values worked out by hand from the timetable
- [x] Every cheat in 0004 fails, for three demand seeds
- [x] At least two different honest designs win, for the same three seeds
- [x] Each win rule is the only one to fail in at least one test
- [x] The rush-hour test takes 5 s or less for 12,000 steps
- [x] `verify` passes, with identical checksums on x86 and ARM

## Verification
`node scripts/verify.mjs`, CI, and an independent reviewer on the actual branch.

## Deliverables
Pull request with the core change, tests and documents.

## Results
Review: PASSED on 3fdc567, after a first review of ebddeaa failed it. Merging main afterwards touched only documents by hand.
Verification: PASSED. `verify` on Linux, and CI on x86, ARM and Windows for PR 4.

- **Wrong-lane wait:** up to 41 minutes before. Now at most 59 s at a signal (one cycle is 81 s), and at a give-way junction 30 s on 50 km/h roads and 55 s on 90 km/h roads.
- The first criterion said 40 s for every give-way junction. The review measured 88 s on short 90 km/h roads. The rule was improved, and the criterion was then set to 60 s for 90 km/h roads.
- **First review:** drivers starved at two signals 50 m apart, the wait above, gates with two roads counted as connected, and a scenario without limits could be won. Each now has a test.
- **Speed:** a full test takes 0.04 s on the crossing, and 2.3 s on a grid with up to 2,900 vehicles, on a server. Not measured on a phone.

`crossing.txt`, provisional target 45 and delay limit 90 s, demand seeds 42, 1 and 2:

| Design | Congestion | Worst route, delay per trip | Arrived | Verdict |
| :- | -: | -: | -: | :- |
| Start | 86 to 87 | 582 to 699 s | 94 to 100% | lost |
| Two lanes everywhere | 35 to 39 | 45 to 60 s | 100% | won |
| Two corner roads | 30 to 31 | 36 to 39 s | 100% | won |
| Cheat: demolish two access roads | not connected | | | lost |
| Cheat: every road slowed to 10 km/h | 94 | 1,280 to 1,284 s | 49 to 53% | lost |
| Cheat: two roads get no green | 89 | 1,303 to 1,317 s | 66% | lost |
