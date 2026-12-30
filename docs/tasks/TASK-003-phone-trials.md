---
id: TASK-003
status: in-progress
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
- [ ] The app installs and starts on the Product Owner's phone
- [ ] Step time, 95% and 99% frame time and memory are recorded there for each vehicle count, and compared with the budgets in [ROADMAP.md](../ROADMAP.md)
- [ ] The Product Owner joins two roads first time in 8 of 10 tries
- [ ] If a budget is missed, decisions 0002 and 0003 go back to the Product Owner with options

## Verification
Readings from the phone. Results from a PC or emulator do not count as passed.

## Deliverables
Pull request with the build setup, the test app file for the Product Owner, and recorded results.

## Results
Review: two rounds, at a3b67e5 and 5598c71. The second found nothing that blocks a trial, and its three smaller points are fixed.
Verification: PARTIAL. The headless tests pass on Linux and the Android app builds, is signed and has 16 KB aligned libraries. Nothing has run on a phone yet.
