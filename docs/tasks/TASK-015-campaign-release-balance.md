---
id: TASK-015
status: done
owner: Codex
---
# TASK-015: Campaign release balance

## Objective
Keep the launch campaign's Hard budgets and hints tied to the intended traffic puzzles.

## Context
Canal, Lane Drop, Ferry and Downtown have documented cheap wins on their scored rush hour. Harvest's cheapest stored win determines a hint that teaches an odd one-way diagonal. [TASK-009](TASK-009-levels-and-road-tools.md)

## Scope
Reproduce the reported shortcuts, adjust the affected scenarios where necessary, and repair the stored designs and budgets that those edits affect. Give Harvest a practical hint.

## Non-goals
Additional goals, new road tools or changes to the general win rules.

## Constraints
Keep existing scenario keys and the progress file format. Keep each revised scenario solvable within its Hard budget and verify its available hints on the scored rush hour.

## Dependencies
The existing traffic search and scenario validator, stored winning designs, and the Godot hint build.

## Files
Affected maps and saved designs under `core/scenarios/`, with focused validation cases as needed.

## Tools and skills
Ponytail, systematic debugging, the traffic search and level validator, and the headless app tests.

## Acceptance criteria
- [x] The reproduced shortcuts in Canal, Lane Drop, Ferry and Downtown fail the scored rush hour.
- [x] Each revised level has a checked win within its Hard budget.
- [x] Harvest's generated hint leads to a checked win without the one-way diagonal.
- [x] The campaign still passes the scenario validator.

## Verification
Replay each shortcut against the existing scenario and its replacement. Check the candidate and stored designs with `traffic_search` and run `node core/check.mjs levels` and the repository checks.

## Deliverables
Revised scenarios, stored solutions and the measured outcomes for the shortcuts and intended wins.

## Results
Review: PASSED at `4286c10`. An independent review replayed the old shortcuts on the original and revised maps, checked the intended wins, and verified that existing saved roads can still load.

| Level | Change | Scored rush hour |
| :- | :- | :- |
| Canal | The route delay limit is 80 s. | The $36k shortcut's worst route waits 85.907 s. The $142k solution still wins. |
| Lane Drop | The congestion goal is 31%. | The $146k and $270k shortcuts score 35.795% and 31.628%. The $390k and $540k solutions still win. |
| Ferry | The congestion goal is 27%. | The $109k shortcut scores 29.262%. Three bridge solutions still win under Hard. |
| Downtown | The scored rush hour uses seed 14. | The saved $230k plan loads with its sign and loses. The $420k solution still wins. The opening dial shows 55.716%. |
| Harvest | The hint follows the $605k widening design. | That design and the $825k bypass both won on all eight sampled rush hours. |

Verification: PASSED. The core integration suite covers the five shortcuts, the level validator passed all 59 levels, and the Godot app suite passed. The reviewer ran the integration tests with the original maps and reproduced all five unwanted wins, then confirmed that the revised maps pass. Both Android archives contain the final scenarios and Harvest hint.
