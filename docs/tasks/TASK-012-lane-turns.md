---
id: TASK-012
status: done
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
- [x] Explicit lane movements control the legal turns for each incoming lane, including combinations, and automatic mode retains the existing assignments.
- [x] An approach edit can be undone and restored after reloading. Existing saved designs still load, and joining a new road along an approach keeps its rules at the original junction.
- [x] A player can configure lane arrows by touch in Free Play. Existing campaign maps keep their available tools.
- [x] Required routes that have been cut off are reported by the existing editor and test flow.

## Verification
Run the core and app tests, especially default checksums, old and new saves, and touch interaction.

## Deliverables
Core lane-turn rules, Godot editor and focused tests.

## Results
Review: PASSED at `4058821`. The independent core review exercised all 49 pairs of turn masks on a two-lane approach and identified redundant history entries when applying an unchanged edit. The app review verified the cut-off route warning and confirmed that Automatic cleared it. It also reproduced a panel covering the approach markers and a repeated selection clearing the draft. The reviewer reran those two cases at 1334 × 600 after the fixes.

Verification: PASSED. All 62 shipped scenarios matched the previous command-line results over 12,000 steps. The Linux verification run had 14 passes, no failures, one unverified Claude CLI check and two configured skips. Both Godot 4.8 app suites passed again after the panel changes, including applying turns, undo, redo, reload and returning to Automatic. The Android touch playtest is pending.
