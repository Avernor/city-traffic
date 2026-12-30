---
id: TASK-004
status: review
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
- [ ] A driver first in line in the wrong lane, beside a steady stream, waits no longer than one signal cycle, or at a give-way junction 40 s on 50 km/h roads and 60 s on 90 km/h roads
- [ ] Congestion matches values worked out by hand from the timetable
- [ ] Every cheat in 0004 fails, for three demand seeds
- [ ] At least two different honest designs win, for the same three seeds
- [ ] Each win rule is the only one to fail in at least one test
- [ ] The rush-hour test takes 5 s or less for 12,000 steps
- [ ] `verify` passes, with identical checksums on x86 and ARM

## Verification
`node scripts/verify.mjs`, CI, and an independent reviewer on the actual branch.

## Deliverables
Pull request with the core change, tests and documents.

## Results
Review: pending
Verification: pending
