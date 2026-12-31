---
id: TASK-010
status: review
owner: thread "Make controls and visuals more engaging"
---
# TASK-010: Look, sound and first minutes of the whole game

## Objective
Every place, road kind and screen of the finished game looks and sounds like one game, and a new player finds the way in without help.

## Context
The Product Owner went to bed on 2026-12-30 with the words "keep working until the game is finished. Improve on every aspect. Visual, sound, music, gameplay" and "continue without my input only based on your judgement". The choices below were made on that instruction and can all be changed later. Levels, tools and rules are built in a separate task at the same time.

## Scope
- A look for each kind of place: its ground, trees, roofs, buildings, light and tune (`PLACES` in `app/scenery.gd`).
- Water with beaches, bridges with their shadow, tunnels, one-way arrows, roundabouts, and a wash that shows slow roads.
- Boats, birds and a balloon. They only decorate.
- Music in three layers that follow the traffic, a hum of cars, birds and a sound for each star, with switches for sound and music.
- Title screen, clouds between places, the levels as stops along a winding road, and a guide on the first level.
- The loop of watching, fixing, testing and winning: happy drivers after a good change, a rush-hour test with drums near the goal, stars that fly in, and "Show me the jam" after a failed test. The Product Owner asked for a loop that is "satisfying and exciting".
- Four more kinds of places for the 50 levels: snow, desert, autumn and night.
- Fewer calls to the graphics chip, and decoration that is left out by itself when a phone cannot keep up.

## Non-goals
Levels, tools, budgets, rules and progress. Any purchase or publication.

## Constraints
- All sound and music is made by scripts in this repository (`app/sounds/make.py`, `app/sounds/music.py`), and all pictures by code or drawn here, so no licence but the font's (`app/fonts/OFL.txt`) applies.
- A paused game draws nothing, so nothing may move by the shader clock.
- Cars in a tunnel stay faintly visible, because the player has to see a queue there.

## Dependencies
The road kinds in the core (one way, bridge, tunnel, roundabout).

## Files
In `app/`: `scenery.gd`, `effects.gd`, `life.gd`, `landmarks.gd`, `hint.gd`, `chapter()` in `levels.gd`, `weather.gd`, `level.gd`, `level_select.gd`, `feel.gd`, `ui.gd`, `dial.gd`, `map_view.gd`, `title.gd`, `clouds.gd`, `coach.gd`, the shaders, `sounds/`, `icons/`, `test_look.gd`, `test.mjs`, a few lines of `main.gd`, and the opacity of cars in tunnels in `native/binding.cpp`.

## Tools and skills
`ponytail`, `rtk`, `godot-gdscript`, `performance-optimization`.

## Acceptance criteria
- [x] Each level key has its own look, and an unknown key gets the plain town
- [x] No tree, field or boat stands where it cannot be: trees and fields out of the water, boats on it
- [x] Bridges are drawn over the cars below them and under the cars on them
- [x] The guide follows what the player does, also after undo, and can be skipped
- [x] `node app/test.mjs` passes
- [ ] `verify` passes, also on Windows and ARM
- [ ] All budgets of the roadmap are met on the reference phone
- [ ] The Product Owner has seen and heard it

## Verification
`node scripts/verify.mjs`, screenshots of every place and road kind, an independent review of the diff, a playtest, and a trial on the phone.

## Deliverables
Pull request, the app file for the Product Owner, recorded results.

## Results
- **Drawing calls** at the crossroads: 305 before, 147 after, close by; 210 before, 52 after, zoomed out. Boats and birds add up to about 50.
- **Reviews:** four, by agents that did not write it. The first found 10 faults and the second 13, among them a tunnel drawn as a shadow, a back button that closed the app, and paused snow that kept drawing. The third looked at those fixes and at the flying time, and found 8, among them praise for a change that cuts off roads. All are fixed. A fourth review of the landmarks and celebrations found 6, such as trees on roofs and a cathedral larger than its block. The last fixes were tested, not reviewed again.
- **Rush-hour test:** the shown test gives exactly the result of the core on all six levels that existed then.
- **Levels side by side:** all 58 were opened and looked at. Many maps looked alike, so 56 of them now have a landmark that fits their story, in place of the houses on one block. The frozen lake is ice with skaters. The new houses stood in the way of the road that the guide shows in the first level; two blocks were taken away, and a test builds that road.
- **Effect of a change:** the found solutions of nine levels were applied to their running jam. In 17 of 20 cases the congestion needed five minutes or more to fall to the goal, or never did, so at normal speed a right answer looked like a wrong one. Now twelve minutes fly by in about seven seconds after a change, and the game says what it did. An old jam hid a winning design in 46 of 154 cases, so the verdict comes from the rush-hour test itself, run on another thread (`app/rehearsal.gd`, about 50 ms on a PC). It is exact, but within 5 points above the goal and 1.5 below it says only that the test will tell. Otherwise it compares with the roads before the change: less congestion, worse, or hardly any difference.
- **Pause:** nothing is drawn while the game is paused, except when a road is being planned, or while the list of levels is open, measured on Linux.
- **Music:** four tunes of 70 to 101 seconds, measured for level and clean loops, not heard by anyone yet.
- **Hints:** after two lost tests the result card offers the next step of the cheapest stored design (`app/hint.gd`). The design is built once on a scratch core, and the first place where the player's town differs is marked, so roads of the player's own do not confuse it. Following the hints wins all 58 levels; so does following them after building the design's roads first, with too few lanes, the wrong way round, or a roundabout where the design has none (33 further cases). Three reviews found 17 faults, among them two hints that alternated for ever after a road was demolished; all but one small one are fixed (in `mall` one hint changes part of the road of an earlier one). A road that the player took away and the design needs is asked for again; in 10 of 66 such towns the hints still end without a win. The last fixes were tested, not reviewed again. The hints do not look at money already spent elsewhere.
- **The rush-hour test as a show:** a playtest found that it ended in a small island of map with cars too small to see. Now the map fills the screen, the camera drifts to where most drivers wait (counted in cells of 30 m, once a minute of the test), the roads turn from green to red, and a red ring marks the place when the goal is passed. A finger on the map takes the camera over. The first look at a level also lands on its longest queue, and the opening card no longer leaves white around the map. The card after a lost test names one problem instead of three.
- **Controls:** the Product Owner found them not always intuitive: a road should offer its lanes when it is touched, and the text for building covered too much of the map. So the tool buttons for demolishing, lanes, one-way and junctions are gone. A touch on a road or junction shows what it can become, with prices, in one row at the bottom; one more touch does it, because undo is free. What is not possible is pale and says why when touched. Building is one slim row, the answer stands at the bottom and never under the finger, Build zooms out, and the map moves along when a stroke reaches the edge.
- **Show me the jam:** after a lost test, the test is repeated up to its worst minute and stands still there, with the place marked. If only one route is too slow, its two ends are marked.
- **Houses for sale:** a road may now lead through most blocks of houses, at $100k each. The plan marks them in yellow and names them beside the price, they come down in dust, and undo brings them back. What cannot give way (water, other buildings) is outlined in red when a road is not possible.
- **After the playtest of 0.7:** roads could be drawn into the white beyond the map, for up to $1.09M, and a swipe left most of the screen white. Now both stop at the edge of the land. Choices that a road never has are not shown, pause and speed make room while building, and the first hint for a new road only names the two places; the drawing follows when the player asks again.
- **Before and after:** a win can be looked at as two towns in the same minutes of the rush hour, with a line between them to pull. Two maps are drawn meanwhile, which is not measured on a phone. The cheapest win of each level is kept as a record: on the level road, on the opening card, and as news when it is beaten.
- **Whole streets (0.8):** the stored wins of the big cities take up to 24 changes, most of them the same change piece by piece. A road that goes on beyond a junction now has a switch, "Whole street": its lanes and directions then change for all of the street, which is marked on the map. A street goes straight on, or bends by at most 50 degrees where nothing goes straighter. It is one change for undo (`Editor::planStreet`). Roads that lead off the map keep both directions.
- **Hints from the jam outwards (0.8):** the hint is now the change nearest to the worst place of the last lost test, and names a whole street where the design treats all of it alike (downtown: 12 hints instead of 20). Following them still wins every level.
- **Room for the map (0.9):** the Product Owner had to move the camera to build. Measured on 1334 x 600, the shape of the reference phone, as the share of the screen under buttons and text, 0.8 → 0.9: nothing chosen 22% → 16%, Build open 25% → 9%, finger drawing 17% → 4%, road drawn 24% → 11%, junction touched 29% → 14%. While building, only what is of use then is shown: the money left, the kind of road, Test, and Undo and Redo once there is something to undo (2% more). They come and go together, because the review found that Redo slid under a finger that tapped Undo twice. `test_look.gd` fails above 13% with Build open or a road drawn.
- **Losing on a slow route (0.9):** the playtest met this near miss most and could not act on it. The core now notes during the test where the cars of each route stand (`Waits` in `rushhour.hpp`). "Show me the jam" zooms to the front of the longest queue of the slowest route, at the minute when it was longest, and draws the way those cars take. The next hint starts from there too.
- **One-way streets the wrong way round (0.9):** the hint now begins with "The other way round".
- **Planning view (0.10):** while Build is open the roads show the colours of their traffic, as "Jams" does, and the congestion stands beside the money. The playtest missed both once the dial and the button made room. It takes half a percent of the screen.

### Phone test, 2026-12-31, app 0.10

The Product Owner ran **Test this phone** on the reference moto g86 power 5G at 60 Hz. All checks reported by the benchmark passed.

| Map, 12,000 steps | Cars on average | Time (5 s limit) | PC checksum match |
| :- | -: | -: | :- |
| Junction | 149 | 0.19 s | Yes |
| Town | 64 | 0.17 s | Yes |
| City | 1,218 | 1.69 s | Yes |

| Cars in the city | Step (0.4 ms limit) | Frame p95 (25 ms limit) | Frame p99 (33 ms limit) | Worst frame | App memory (300 MB limit) |
| -: | -: | -: | -: | -: | -: |
| 1,063 | 0.175 ms | 17.1 ms | 17.4 ms | 17.8 ms | 222 MB |
| 1,567 | 0.177 ms | 16.8 ms | 17.0 ms | 18.2 ms | 223 MB |

Both runs held 60 fps with all decoration enabled. The app memory figures may exclude graphics memory. The road preview took 13.3 ms (50 ms limit), and applying and drawing the change took 78.3 ms (100 ms limit).

The Product Owner reported smooth play without stutters. The controls felt clunky and are the first playtest issue to investigate.

Battery drain, performance on a cheaper phone, sound, vibration, and the two-map **Before and after** view still need playtesting.
