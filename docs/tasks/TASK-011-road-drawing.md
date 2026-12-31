---
id: TASK-011
status: done
owner: Codex
---
# TASK-011: Road drawing modes and picker

## Objective
Make it easy to draw a straight road, shape a curve, and see the angle at a connection before building.

## Context
The v0.10 phone playtest was smooth. The Product Owner found it hard to draw a straight road and asked to choose the road type before each stroke using the tools the map already allows.

## Scope
Default to Straight, offer Curved for freehand strokes, and show the smaller angle between the preview and the existing road at a join. Use a picker for the available road widths, one-way options, bridges and tunnels. The one-lane one-way option can build a small connector to a ground highway.

## Non-goals
Campaign tool unlocks, a separate motorway merge model, and per-lane turn arrows.

## Constraints
Use the existing editor for validation, cost, joins, undo and redo. Keep the picker reachable from the road preview so the player can change the choice before building.

## Dependencies
The existing road tools in TASK-009.

## Files
The road editor and its tests in `core/`, `app/native/binding.cpp`, `app/tools.gd`, `app/main.gd`, `app/test.gd`, and this file.

## Tools and skills
Ponytail, Godot GDScript and headless testing.

## Acceptance criteria
- [x] A wobbly stroke in Straight mode yields a straight planned road. Curved mode still allows a freehand curve and its middle handle.
- [x] A perpendicular connection shows 90° on the map. A free endpoint shows no angle.
- [x] The player can choose a supported road type before drawing or change it in a preview. Campaign tools still follow the level data.
- [x] Building, preview price, undo and redo work through the normal controls.

## Verification
Run the app tests and check the picker and its preview controls at the reference phone aspect ratio.

## Deliverables
Road picker, drawing mode, join angles, and tests.

## Results
Review: PASSED at `a99de34`. An independent review reproduced two problems in the first version. A nearby junction could kink a straight stroke, and an endpoint under a bridge could show an angle without joining. The reviewer reran both cases against the corrected commit and checked the picker at 1334 × 600.

Verification: PASSED. The Linux core and Godot 4.8 app tests exercise straight and curved strokes, join angles, changing a preset, and the campaign picker restrictions and layout. The Android touch playtest is pending.
