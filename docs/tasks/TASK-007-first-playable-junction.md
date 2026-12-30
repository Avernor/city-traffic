---
id: TASK-007
status: in-progress
owner: thread "Build first playable junction"
---
# TASK-007: First playable junction

## Objective
The Product Owner can play one jammed junction on the reference phone from start to win: see the jam, change the roads within a budget, take the rush-hour test, and learn what to improve (roadmap milestone 6).

## Context
Prototype scope: [VISION.md](../VISION.md) and section 16 of the Product Owner's brief. Win rules and "the budget limits the finished design": [0004](../decisions/0004-congestion-and-victory.md). Two balance faults were known: removing the traffic light was free and sometimes won ([TASK-004](TASK-004-rush-hour-test.md)), and widening the junction beat every other fix (trial in 0004).

## Scope
- Scenario file: `budget` for Easy, Normal and Hard, and `block` for buildings that no new or wider road may touch.
- `core/scenarios/junction.txt`, balanced with final prices, target and delay limit.
- Core: the congestion of the moment, and a rush-hour test that can be shown while it runs.
- App: start card with the goal and the three budgets, congestion and money left at all times, the test on the map at high speed, a result that says which rule failed, and buildings on the map. The older maps stay as free play.

## Non-goals
Everything VISION.md lists as not in the prototype. Saving designs, heat maps, per-road statistics, a second level, sound.

## Constraints
- A design may go over budget while the player is working on it, because 0004 limits the finished design. It cannot take the test.
- Difficulty changes only the budget.
- The app decides nothing about winning. It shows what the core says.

## Dependencies
Milestones 3, 4 and 5 (merged).

## Files
`core/src/editing`, `core/src/rushhour`, `core/src/scenario`, `core/scenarios/junction.txt`, `core/tests/`, `app/`, this file, and the lines about milestone 6 in the other documents.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-export`.

## Acceptance criteria
- [ ] The untouched junction scores over 80, and taking the lights away, alone or with a wider main road, loses, for three demand seeds
- [ ] At least two different kinds of change win on Hard and at least three on Normal, for three demand seeds
- [ ] New or wider roads that touch a building are refused, and the reason is shown
- [ ] A design over budget or with a cut-off route cannot take the test, and the app says why
- [ ] The test shown on the map gives exactly the verdict of `rushHourTest`
- [ ] The congestion of the moment, averaged over a test, is within 5 points of the test's congestion
- [ ] A headless test plays the level by touch: loses, changes the roads, wins, and tries a harder budget
- [ ] `verify` passes, with identical checksums on x86 and ARM
- [ ] The Product Owner has played it on the reference phone and says whether it is fun

The roadmap also asks for five new players. That follows once the Product Owner likes it.

## Verification
`node scripts/verify.mjs`, an independent review of the diff, and a trial on the phone.

## Deliverables
Pull request, the app file for the Product Owner, recorded results.

## Results
Review: pending
Verification: pending

### Balance
Highest congestion of the three thirds, target 45, for demand seeds 42 (the one in the game), 1 and 2. `traffic_tests integration` repeats this.

| Design | Cost | Congestion | Verdict |
| :- | -: | :- | :- |
| As it is | 0 | 89, 89, 89 | lost |
| No lights | 0 | 88, 89, 88 | lost |
| Wider main road | $450k | 71, 66, 67 | lost |
| Wider main road, no lights | $450k | 76, 79, 80 | lost |
| Two ways round, lights stay | $552k | 51, 63, 59 | lost |
| North road led round, wider west road, no lights | $513k | 36, 34, 44 | won |
| Two ways round, no lights | $552k | 28, 28, 28 | won |
| Two ways round, wider at the lights | $747k | 41, 40, 42 | won |
| Four ways round, lights stay | $1,225k | 33, 31, 33 | won |

- **Free light removal:** both roads are now almost equally busy, so nobody finds a gap without lights. It lost for all 30 demand seeds tried (83 or more).
- **Widening:** houses keep the north and south roads narrow, so widening helps only the main road, and alone it always loses. That made its price of $700 a metre needlessly high; it is now $500.
- **Search for cheap wins:** about 9,000 designs, made by random changes to the best so far. The cheapest that won for all three seeds cost $513k; one of $415k won for two of them. Budgets: $1.25M, $800k and $600k.
