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
- **Houses:** all are for sale, also those along narrow streets. Only landmarks, special buildings (airport, border, citadel, games, pass, rails) and the first crossroads refuse a road.
- **Honest wins only:** two reviews found cheapest wins that no player would build, and wins that held on three rush hours by luck. The search now refuses a new road that leads nowhere or that fewer than 20 cars use, a road built only to be demolished, and a win that doesn't hold on at least three of five other days. `node core/check.mjs levels` refuses the first two, and proves that with two levels in `core/tests/tricks/`.
- **Fewer cars** (3 to 13%) in the levels whose designs won only by luck.
- **Bold wins:** downtown falls to one-way streets in alternating directions ($400,000), games to one curved road and a roundabout, capital to closing the outer ring, weave to a flyover, ladder to the missing rung that its title names (two stars, widening is cheaper).
- **Budgets:** Hard is a quarter above the cheapest known win, and a tenth above it where that costs more than a million.
- **Unverified:** everything on a phone.
- **Open:** The cheapest win of harvest is an odd one-way diagonal, and the hints teach it. Second goals are an idea and not decided.

## Fourth round, after the playtest of 0.8
- capital, games, canal and downtown have 3 to 10% more cars. In capital, closing the ring alone no longer wins. Every level opens at least 4 points over its goal, and the level check demands it.
- downtown's goal is 50%. One-way streets win only if the outer ones lead round anticlockwise, and the story says so.
- alleys has no signs any more, so that lights and a wider street win. noleft and priority are still won by one no-left sign.

## Fifth round, after the review of the fourth and the playtest of 0.8
- capital has no traffic lights at the start and no signs any more: taking the lights away was free, and one sign more won for $60,000. It has 15% more cars than in 0.8 and a delay limit of 110 s. No single step wins, with the level's own rush hour. The known wins are closing the ring with one roundabout and one wider road ($636,000), and four smaller changes ($415,000). Closing the ring plus one junction or road can win by luck, from $456,000.
- oldnew, shift, lanedrop and dumbbell were each won by widening one road. They have 9 to 18% more cars, and that widening alone now loses with the level's own rush hour.
- **Open:** the wins of oldnew hold on only two or three of nine other days. Budgets come from wins that also hold on other days, but a player is judged on the level's one rush hour. So a lucky design can win far below Hard, as in canal ($36,000, Hard is $190,000) and lanedrop ($270,000, Hard is $600,000). In downtown, only the north-south streets one-way and one no-left sign win for $250,000; Hard stays at $550,000 so that the plan in the story earns three stars.

## Sixth round, after the playtest of 0.9
- Levels 11 to 18 could all be won without drawing a road. The school and the container port now come earlier, and wrongway later, so that at most three such levels follow each other between levels 10 and 25.
- ferry was won by widening four old roads, although its story asks for a new way across. Roads there can no longer be widened, and it has 4% fewer cars. A new bridge wins at each of five places tried.
- A bridge costs three times and a tunnel five times as much as a road, but the stored designs spanned the whole way with them. `core/levels/shortspan.py` builds normal road up to the water. That, and a search with cheaper bridges, gave cheaper versions of a stored win or new cheaper wins in 11 levels, such as ferry ($742,000 instead of $1.26 million) and locks ($943,000 instead of $1.64 million). The budgets of 10 of them follow, and river keeps its own.
- **Open:** in ferry some pairs of small roads near the corners win without a bridge by luck, from $123,000 (Hard is $950,000). None of 258 single stubs does.
- **Open:** after a good bridge the dial can stay high for some minutes, because the jam that is already there has to clear first. The test starts with empty roads and is not affected.
