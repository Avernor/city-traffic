---
id: TASK-012
status: review
owner: Codex
---
# TASK-012: Per-lane turns at junctions

## Objective
Let a player choose which approaching lanes can turn left, go straight, or turn right.

## Context
The Product Owner chose per-lane turns as the next form of lane management. Lane count and one-way changes already exist. Existing campaign tool lists keep their current rules.

## Scope
Add a Free Play lane-turn editor for ordinary junctions. Choose an approach, configure one or more allowed movements per incoming lane, and apply or return to automatic lane assignments. A future campaign map can opt in with `turn-lanes`.

## Non-goals
Ramp merge geometry, editing roundabout lanes, custom signal cycles, and adding the tool to existing campaign maps.

## Constraints
Use the existing deterministic traffic core and road editor history. Preserve older saves and automatic turns on existing designs. Respect junction-wide restrictions and show when required routes are cut off. Reset assignments on an approach if its lane count or direction changes.

## Dependencies
The existing road editor and junction turns.

## Files
`core/src/`, `core/tests/kinds_tests.cpp`, `app/native/binding.cpp`, `app/lane_turns.gd`, `app/tools.gd`, `app/main.gd`, `app/test.gd`, and this file.

## Tools and skills
Ponytail, C++ core checks and Godot headless testing.

## Acceptance criteria
- [ ] Explicit lane movements control the legal turns for each incoming lane, including combinations, and automatic mode retains the existing assignments.
- [ ] An approach edit can be undone and restored after reloading. Existing saved designs still load, and joining a new road along an approach keeps its rules at the original junction.
- [ ] A player can configure lane arrows by touch in Free Play. Existing campaign maps keep their available tools.
- [ ] Required routes that have been cut off are reported by the existing editor and test flow.

## Verification
Run the core and app tests, especially default checksums, old and new saves, and touch interaction.

## Deliverables
Core lane-turn rules, Godot editor and focused tests.

## Results
Core verification passed. All 62 shipped scenarios matched the previous command-line results over 12,000 steps. The first Godot 4.8 run verified a lane edit, undo, redo, and reload through the Free Play controls. Final verification and review are pending.
