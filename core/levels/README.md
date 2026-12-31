# How the levels are made

The game reads only `core/scenarios/`. These scripts (Python 3, nothing else needed) wrote the files there, after `node core/check.mjs build`.

| File | Holds |
| :- | :- |
| `country_and_old.py`, `water_and_business.py`, `seasons_roads_city.py` | The levels: roads, who drives where, tools, goal, story |
| `by_hand.py`, `hand/` | Levels that were drawn as files. Only their demand is changed. `junction.txt` is not touched at all |
| `kit.py` | What the levels are described with |

1. `python3 core/levels/balance.py 6 KEY...` picks the demand at which the level jams but can be won, looks for different kinds of wins and stores them. 6 is the seconds for each search; big levels multiply it.
2. `python3 core/levels/more.py 25 KEY...` looks longer for a second kind of win.
3. `python3 core/levels/tidy.py` leaves out what the stored designs don't need. `python3 core/levels/cheaper.py 10` then looks for cheaper wins, again and again. Without it, Hard is too generous. `shortspan.py KEY` turns the needless part of a bridge or tunnel into normal road, which no search finds by itself. `python3 core/levels/harder.py KEY 1.1 60` puts more cars into a level that one cheap change wins, and `steady.py KEY` takes a few out where the stored wins hold only by luck. So the demand in a scenario file can differ from every scale in its script: the file counts.
4. `python3 core/levels/town.py` adds houses for sale that are in nobody's way.
5. `python3 core/levels/budgets.py` sets the budgets from the stored wins and drops wins that no budget allows.
6. `python3 core/levels/order.py` writes the list in `app/levels.gd`, in playing order.
7. `node core/check.mjs levels` proves the result.

`balance.py` starts a level from nothing (or from a design in `hand/`), so do steps 3 to 6 again after it. The search refuses tricks: a new road that leads nowhere or that hardly anyone uses, a road built only to be demolished, and a win that doesn't hold on other days. The searches depend on the speed of the computer: a second run finds other wins, not the same files.
