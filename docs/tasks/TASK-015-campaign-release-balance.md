---
id: TASK-015
status: in-progress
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
- [ ] The reproduced shortcuts in Canal, Lane Drop, Ferry and Downtown fail the scored rush hour.
- [ ] Each revised level has a checked win within its Hard budget.
- [ ] Harvest's generated hint leads to a checked win without the one-way diagonal.
- [ ] The campaign still passes the scenario validator.

## Verification
Replay each shortcut against the existing scenario and its replacement. Check the candidate and stored designs with `traffic_search` and run `node core/check.mjs levels` and the repository checks.

## Deliverables
Revised scenarios, stored solutions and the measured outcomes for the shortcuts and intended wins.

## Results
Review pending. Verification pending.
