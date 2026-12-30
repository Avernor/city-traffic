# Round 4: version 0.7.1 (de7eba0), 2026-12-30

Played by touch in the real app, without a screen, sound or vibration. First looks of all 59 levels were opened; the
checks below were played on the levels named. No level files had changed since 0.7, so not all levels were played again.

| Finding from round 3 | Result |
| --- | --- |
| Roads drawn off the map | Solved: a stroke out over the edge in `toofar` stops on the land. Only strokes to the right edge were tried. |
| White void after a swipe | Solved in `toofar`: only a strip of white is left. |
| Odd first hint in `airport` | Solved: it names and marks the two places. `harvest` was not checked again. |
| Choices that a road never has | Solved in `dumbbell`. |
| Pause and speed cover the map while building | Solved. |

New in 0.7.1, both work: "Before and after" on a win (`hospital`: 82% beside 16%, a clear reward), and the record on
the level road, on the opening card and as the way to the next star (`village`).

Still weak, worst first:

1. A road that touches no other road can be built, costs money and does nothing, and nobody says so (`toofar`, 900,360
   to 1180,360 on the screen, about $180k).
2. `morning` (level 4) opens with white in the lower left, 13% of the map area in view; `promenade` 10%, `locks` 8%,
   all others 4% or less.
3. Big cities have no short way to win yet: in `downtown` four roundabouts and six widenings ($1.08M) end at 72%, goal 45%.
4. `riverside`: two bridges reach 37% (goal 45%) and still lose on one slow route, 124 s of waiting with a limit of 100 s.
   The card says so clearly.
