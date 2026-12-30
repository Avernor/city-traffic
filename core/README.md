# Traffic core

A C++17 library without Godot or any other dependency. It loads a road network, runs traffic on it and gives the same result every time, on every device.

| File | Holds |
| :- | :- |
| `src/network` | Nodes and roads, and what follows from them: lanes, turns, conflicts, priorities, signal stages |
| `src/scenario` | The scenario file |
| `src/editing` | The player's changes to the roads: validity, cost, undo and redo |
| `src/traffic` | Vehicles, junction rules, routes, entry queues, gridlock |
| `src/rushhour` | Congestion, the win rules and the rush-hour test |
| `tools/run.cpp` | Runs a scenario file and prints a report, or gives it the rush-hour test |
| `tools/search.cpp` | Looks for the cheapest designs that win a level, and checks stored ones |
| `tools/design.hpp` | Designs as text |
| `scenarios/` | The levels; `scenarios/solutions/` holds designs that win them |
| `tools/bench.cpp` | Speed, and the effect of the step length |
| `check.mjs` | The checks that `scripts/verify.mjs` calls |

## Use
Needs CMake and a C++17 compiler.

- `node core/check.mjs build`, then `build/core/traffic_run core/scenarios/town.txt 30` (on Windows `build/core/Release/traffic_run.exe`).
- `build/core/traffic_run core/scenarios/crossing.txt test` gives the scenario's own roads the rush-hour test.
- `build/core/traffic_search core/scenarios/river.txt 1200000 20` looks 20 seconds for a win within $1.2M. `without bridge,lanes` leaves tools out, `scale 1.1` adds demand, `from FILE` starts from a design, and 0 seconds only judges it.
- `node core/check.mjs levels` checks every level with stored designs: lost untouched, won by each design for three rush hours, one of them within the Hard budget.
- `build/core/traffic_tests unit "side road"` runs the tests whose name contains the text.
- `build/core/traffic_bench speed` and `build/core/traffic_bench steps core/scenarios`.

## Scenario file
One item per line, `#` starts a comment. Metres, x to the right and y down.

```
traffic-scenario 1                              # Always first: the version of the format.
seed 42                                         # Optional.
budget 1250000 800000 600000                    # Optional: the most a design may cost on Easy, Normal and Hard.
block -90 -90 -14 -14                           # Optional: a building, left top right bottom. New and wider roads keep clear.
house 40 -90 90 -40                            # Optional: houses for sale. A road may take their place, for $100,000.
water -300 40 300 40 300 90 -300 90              # Optional: corners of a lake or river. Only bridges and tunnels cross it.
tools build demolish lanes lights               # Optional: what may be used. Also: one-way roundabout signs bridge tunnel.
target 45                                       # To win: at most this congestion, in percent...
delay-limit 90                                  # ...and at most this average delay on any route, in seconds.
node west -400 0                                # Name, x, y. Junctions are give way...
node centre 0 0 signal                          # ...unless marked as a signal.
road west centre lanes 1 speed 50 via -200 30   # Two-way, 1 or 2 lanes each way, km/h, optional points between.
road centre east lanes 3 speed 50 one-way bridge # One way from the first name to the second, up to 4 lanes; bridge or tunnel.
demand west east 420                            # Trips an hour. Both ends have exactly one road.
required west east                              # Must always stay connected.
```

## Rush-hour test
Formula and rules: [decision 0004](../docs/decisions/0004-congestion-and-victory.md). `rushHourTest(original, design)` judges a changed network against the original scenario, and the result says which rule failed.

- Empty-road times are worked out from the original network, so they need no line in the file.
- Every route with demand must stay connected, not only the `required` ones, and both its ends must have exactly one road, as in a scenario file. If not, nothing is simulated.
- The test ends as soon as every measured trip has arrived.
- Without `target` and `delay-limit` nobody can win.
- The core does not refuse a design over budget. The app compares `Editor::cost()` with the budget before a test.
- `congestionNow` measures the roads at one moment, to show while playing. Its average comes close to the congestion of a test.
- `junction.txt` is the first level, balanced in [TASK-007](../docs/tasks/TASK-007-first-playable-junction.md). The values in `crossing.txt`, now free play, were never balanced: removing its light, a free change, wins for some demand seeds.

## Changing roads
`Editor` plans a change, says what it costs or why it is impossible, and makes it on `commit`. `Traffic::changeRoads` takes the new roads over while cars are driving.

- A new road follows the finger as one smooth curve, or is straight if the finger nearly was. It allows 50 km/h, less in a tight bend, and becomes a junction with every road it crosses. Its ends, and its crossings, go to a junction that is less than 30 m away.
- Roads that lead off the map cannot be demolished or turned around, so every place with demand keeps exactly one road.
- The cost compares the finished design with the original roads, whatever happened in between. A widened original road costs less than a new one. The prices are in `editing.hpp`.
- Bridges and tunnels slope for 20 m at each end, so they span 60 m or more, and only join other roads at their ends. A tunnel passes under buildings, too.
- A roundabout is one junction for the player. For the traffic it becomes a ring of short one-way roads with a radius of 24 to 45 m, where cars on the ring go first (`withRoundabouts`). It needs that much space.
- `save` writes the design as text and `restore` reads it. A text for other original roads, or a damaged one, is refused.
- A new or wider road stays a metre clear of buildings. Roads that were there already may be closer.
- Traffic lights go when a junction is left with fewer than three roads, and pieces of one road that no longer meet anything are joined again.
- Cars on unchanged roads and junctions notice nothing, and every car keeps its planned way as long as roads still lead there. The rest keep their place, or close up where the road has less room. Cars in a changed junction jump to the start of the road they were taking. Cars that lose their road, their way or their space are taken away and counted as `stranded`.
- New traffic lights may start on red. A car that is already too close to stop then still goes.

## How traffic behaves
- Traffic drives on the right.
- A driver passes the stop line only with clearance: the road beyond has space for it and for everyone cleared before it, and no crossing path is in use. Cleared vehicles wait only for vehicles cleared earlier, so nobody gets stuck inside a junction. Gridlock can still form around a block, and is reported once it has lasted a minute.
- At a give-way junction the straightest pair of roads has priority; between equals, more lanes win, then the higher speed limit. A sign can choose another pair. Roads that only lead to a dead end or back to the junction never have priority.
- At a signal, opposite roads share a 30 s green in which left turns wait for oncoming traffic, followed by 6 s for left turns only. A favoured road gets 45 s and the other 20 s. Left turns can be forbidden at any junction.
- On a one-way road all lanes go the same way, and cars change to the lane that leads on, one at a time.
- A car enters a roundabout only while the ring keeps a free space, so a ring cannot lock itself.
- With several lanes, the kerb lane turns right, the inner lane turns left, and both go straight on. A driver first in line in the wrong lane trades places with one beside them in the same position, or takes another turn after 10 s. Otherwise the first driver beside them who can stop in comfort lets them in.
- Drivers pick a lane that also suits the junction after the next one, where there is a choice.
- Trips are drawn from the seed in five-minute blocks and never depend on the roads.

## Known limits
- Lane changes happen in one step, without a sideways movement to draw.
- Drivers start to deal with a junction only on the road that leads to it, so roads shorter than about 60 m between junctions slow traffic down.
- Drivers enter the map in whichever lane is free. If nearly all of them need the same lane further on, some cut in at the last moment, which costs that lane capacity. On overloaded roads where 95% of drivers turned the same way, average trips took up to about a quarter longer than without cutting in.
- A driver first in line in the wrong lane waited up to 55 s at a give-way junction with 90 km/h roads, and at most 30 s with 50 km/h roads. At a signal it can take one cycle.
- Most drivers do not look for another way after they set off, so they wait behind a road closed with `setBlocked` until it opens.
- With a 70 km/h main road, side-road drivers want a gap of 7.1 to 7.7 s instead of 6 to 7 s.
- Roads that cross without a node do not notice each other. That is how bridges work.
