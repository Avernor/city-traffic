---
id: TASK-008
status: review
owner: thread "Make controls and visuals more engaging"
---
# TASK-008: Look, feel and curved roads

## Objective
The first level looks and feels close to a finished game, so that the Product Owner can judge whether it holds a player.

## Context
The Product Owner on app 0.3: "It was fun but the controls and visuals don't keep you entertained", then: "I want to see us and judge it closer to the finished product. Looking pretty with satisfying animations and road mechanics, the map looking better". This brings parts of milestones 8 (curved roads) and 10 (art, sound) forward.

## Scope
- Map: meadows, houses with height, trees that make way for roads, shadows, clouds at the edge, new cars. Drivers who wait for long turn red.
- Roads: curved strokes, dots to pull a planned road into shape, a click when something joins, movement when a road is built or removed, prices that float up, the choice beside the plan.
- Screens: new buttons, cards and font, a congestion dial, a money bar, congestion by the minute in the rush-hour test, sound and vibration that can be switched off.

## Non-goals
Other new tools, new levels, music, any change to budgets, prices, target or win rules.

## Constraints
- Houses stand only on blocks, because the player reads from them where nothing can be built.
- Effects only decorate. The roads change at once, whatever is still moving on the screen.
- Everything is made here or free to publish: the font is Fredoka (SIL Open Font License, `app/fonts/OFL.txt`), the sounds come from `app/sounds/make.py`, the icons were drawn for this app.

## Dependencies
Milestone 6 (merged).

## Files
`app/`, `core/src/editing`, `core/tests/editing_tests.cpp`, `core/README.md`, this file, and the lines about curved roads and this task in the other documents.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`, `godot-export`.

## Acceptance criteria
- [x] A bent stroke becomes one smooth road that joins what it crosses. A nearly straight one is exactly straight, so earlier designs score the same
- [x] Too tight a bend is refused with a reason, and a tight one has a lower speed limit
- [x] Random curved edits can be undone exactly, also with traffic on them
- [x] Curves do not make the level trivial: no win under $300k was found
- [x] The level can be played to a win by touch, tested headless
- [ ] `verify` passes, with identical checksums on x86 and ARM
- [ ] All budgets of the roadmap are met on the reference phone
- [ ] The Product Owner says whether it now holds a player

## Verification
`node scripts/verify.mjs`, screenshots of every screen, an independent review of the diff, and a trial on the phone.

## Deliverables
Pull request, the app file for the Product Owner, recorded results.

## Results
- **Balance with curves:** a throwaway search over 10,264 designs with curved and straight roads, four runs of about a minute, Hard's budget. The cheapest win costs $323k, and it loses for the other two demand seeds tried. The cheapest known win before was $382k with straight roads. Budgets are unchanged.
- **Review:** by an agent that did not write it. It fuzzed about 36,000 strokes without a hang, crash or wrong undo, and found the old and new code agree on every straight road in the level. It found four faults in the app: a paused game kept drawing, changing the width could move the ends of a road, undo in the middle of a stroke caused errors, and a second finger while pulling a dot threw the plan away. All are fixed, with tests for the last three. The fixes were tested, not reviewed again.
- **Pause:** 60 frames a second while playing, none while paused, measured on Linux.
- **UNVERIFIED:** speed on the reference phone, sound and vibration on a phone.
