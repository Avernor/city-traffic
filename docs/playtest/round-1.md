# Playtest round 1: app 0.6

2026-12-30. Played by Claude through real touch events, looking at screenshots. All 58 levels were opened and tested untouched; nearly all were then tried on Normal with the first idea that the map or the story suggests, some with retries. In about a dozen the change was refused, cut off a route or cost too much, so about 45 had a changed design go through the test. An automated player cannot feel fun, and speed, sound and vibration need a phone.

## Findings, worst first
Look and feel (sent to the visuals thread):
1. The rush-hour test is watched from so far away that cars cannot be seen, and the map is an island in a blank screen.
2. After choosing a budget, the camera often shows no jam: airport, toofar, ferry, ladder, weave, stadium, games, shortcut, capital, slip.
3. The verdict after a change is "Old jams clear slowly" for disasters, duds and winners alike: sideroad and stagger with lights, weave with roundabouts, toofar with a second bridge.
4. "Show me the jam" restarts the traffic and shows a calm map (funnel).
5. "A building is in the way" and "route is cut off" do not say where.
6. The intro card leaves the map in a white void. The card of a lost test has too many numbers.
7. "Ready for the test!" and then lost on the slow-route rule (river).

Levels and tools (sent to the levels thread):
1. The obvious road is blocked by a house in ladder, ferry, estate, hospital, promenade, beltway, games.
2. square announces roundabouts, but none fits there; neon offers them too. In shortcut, removing the short cut makes it worse (80% against 77%).
3. fiveways, doubles and school are each won by one obvious roundabout tool, in a row. container is one sign.
4. Three stars at the first try with much budget left: border, hospital, stadium, toofar, oldnew, lanedrop.
5. ribbon is won by three widenings for $240k, with a Hard budget of $1.6M. The stored wins of the big cities take 31 to 42 single edits; whether a player needs that many is not known.

Good: the first-level guide, drawing roads, and the near misses of funnel, shift, river, riverside and promenade.

## Playing again
`tools/` holds the player: copy it to `/tmp/play`, run `node app/build.mjs linux`, `bash boot.sh [app folder]`, then `bash batch.sh round1-3.txt`. It needs `godot`, `xvfb-run` and Pillow.
