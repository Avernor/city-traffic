---
id: TASK-009
status: review
owner: thread "Build all levels and road tools"
---
# TASK-009: All road tools and at least fifty levels

## Objective
The whole game can be played: every road tool of the brief, and at least 50 levels that each pose their own problem and can be won in several ways.

## Context
The Product Owner, 2026-12-30: "One way roads, curved, etc." are expected; "some levels will end fast, some will require much bigger changes deeply rooted in the city"; "aim for at least 50 levels. But most importantly make sure the game loop is satisfying and exciting"; "continue without my input only based on your judgement". The choices are in decision record 0005.

## Scope
- Core: one-way roads, bridges, tunnels, roundabouts, priority and longer green, no left turns, one to four lanes, water, tools per level, saving and loading of a design.
- App: buttons for them, the level list, stars, saved progress and saved roads.
- Levels, and a search tool that proves that each can be won and sets its budgets.

## Non-goals
Looks and sound (TASK-010). Motorway-only junction types: they are built from one-way roads and bridges.

## Constraints
- `core/` does not reference Godot, and the same design gives the same result on every machine.
- The performance limits in `docs/ROADMAP.md`.
- Easy, Normal and Hard only change the budget.

## Dependencies
None.

## Files
`core/`, `app/native/binding.cpp`, `app/tools.gd`, `app/main.gd`, `app/level.gd` (introduction), `app/levels.gd`, `app/progress.gd`, `app/level_select.gd` (data), `app/test.gd`, `app/build.mjs`.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`.

## Acceptance criteria
- [ ] Each road tool works in the core and in the app, with a price, undo and a reason when it is refused
- [ ] At least 50 levels
- [ ] Each level is lost when nothing is done, and stored designs win it on Hard for three rush hours
- [ ] No level but the ones meant as a quick puzzle is won for free
- [ ] Progress and roads survive closing the app
- [ ] An independent review has no open findings, and `verify` passes
- [ ] The Product Owner has played it

## Verification
`node scripts/verify.mjs`, the search tool, a playtest, a trial on the phone.

## Deliverables
Pull requests, recorded results.

## Results
- **Independent review, 2026-12-30:** nine findings. Two were serious: "no left turns" crashed the game while a car was turning left, and a chain of two stubs won a level for $70k. All nine are fixed; the serious ones and the damaged saves have tests.
- **Speed of the core:** 0.13 ms a step at 1,000 cars on a server (limit there 0.2).
- **Levels:** `node core/check.mjs levels` proves each one: lost untouched, won by its stored designs for three rush hours, one of them within the Hard budget.
- **Independent review of the levels, 2026-12-30:** one level (dumbbell) could be won for free. Fixed, and the check now refuses a level that is won by taking its lights away; that also showed oldtown and nightshift, which were rebuilt. Three levels offered a tool without a button, and some stories did not match their map: fixed.
- **Open from that review, for the next version:** Hard is too generous in about a dozen levels, because cheaper wins exist than the stored ones. The last levels (capital, games, downtown) are mostly won by widening everything. The no-left sign solves noleft, priority and alleys. In border the guard post can be widened. In pass a tunnel costs more than any budget.
- **UNVERIFIED:** everything on a phone.

## Second look at the fixes

An independent reviewer looked at the fixes above and found six problems. Two are fixed in the same pull request: forbidding left turns at a junction could still crash the game when a car was only just leaving the junction before it (a new test fails without the fix), and a level checker that crashed counted as a pass. Four are open and belong to the levels that follow: the level "canal" is won untouched with its own seed, which the check does not see; the check leaves out the first six levels; a saved design is accepted although speed limits, lights, buildings or water of its level have changed; and two fixes have no test that notices when they are gone.

## Second round, after the playtest of 0.6
- **Done:** one-way roads in level 4 ("morning", one tap: 83% to 18%), square, neon and wrongway rebuilt around them. Houses for sale (decision 0005, point 9). airport, school, stadium, container, border, pass, ribbon, games and riverside rebuilt. Stored designs without useless lines, cheaper wins, budgets set again. 59 levels.
- **Checked:** the level check (59 levels, 0 problems), unit tests, both app tests. The roads that the playtest was refused in ladder, ferry, hospital, promenade and beltway can now be built.
- **Unverified:** everything on a phone.

## Third round, after the review and the playtest of 0.7
- **Loose ends:** the review of 0.7 found that some cheapest wins had a new road that leads nowhere. The search never accepts such a design now, and the level check refuses it.
- **Houses:** all are for sale, also those along narrow streets. Only landmarks, special buildings (airport, border, citadel, games, pass, rails) and the first crossroads refuse a road.
- **Bold wins:** downtown falls to one-way streets in alternating directions ($400,000, widening costs $1,645,000 or more), games to a single bridge ($1,448,000) or a cheaper mix, capital to closing the outer ring and widening parts of it ($1,356,000), weave to one slip road, ladder to the missing rung that its title names.
- **Budgets:** the search for cheaper wins ran with houses for sale. Hard is a quarter above the cheapest known win, and a tenth above it where that costs more than a million.
- **Checked:** see the pull request. **Unverified:** everything on a phone.
- **Open:** noleft, priority and alleys are all won by one no-left sign. The cheapest win of harvest is an odd one-way diagonal, and the hints teach it. Second goals are an idea and not decided.
