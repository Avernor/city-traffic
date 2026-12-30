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

## After 0.7.1: branch claude/project-thread-gorjc4 at 49d078c

Played on Normal, each design from the untouched level. "Free" means the traffic lights removed, which costs nothing.

- Solved: a road that touches no other says "It joins no other road yet"; `morning` opens closer, though some white
  is left at the left edge.
- "Whole street" (one tap widens all that goes straight on) makes `downtown` shorter without giving it away:

| `downtown`, goal 45% | Worst congestion | Cost |
| --- | --- | --- |
| Four inner lights free | 88% | $0 |
| Four outer streets wide, lights kept | 70% | $2.12M |
| Two outer streets (north to south) wide, lights free | 51% | $1.06M |
| Three outer streets wide, lights free | 36%, lost on one slow route (108 s, limit 100 s) | $1.59M |
| Four outer streets wide, lights free | **won, 30%** | $2.12M |

- `capital` is better than rounds 1 and 3 said. The outer ring has a gap in the north west, and closing it is the bold move:

| `capital`, goal 45% | Worst congestion | Cost |
| --- | --- | --- |
| Gap closed (-283,-283 to 0,-400), nothing else | 36%, lost on one slow route (110 s, limit 100 s) | $406k |
| Seven ring roads wide, inner lights free, four roundabouts on the ring | **won, 38%** | $1.55M |
| Gap closed, ring wide, inner lights free | **won, 24%** | $1.66M |

Still weak, worst first:

1. "Whole street" is never of use in `capital`: the ring bends about 45 degrees at each corner and the limit is 26, and the
   avenues are blocked. The ring takes eight separate widenings.
2. The first full idea already earns three stars in both (Hard is $2.65M and $1.95M), so there is no reason to try again.

## A street that follows bends (da7c222)

- Solved: in `capital` the seven ring roads are one street, and all eight are once the gap is closed. Two moves then win: gap closed
  and ring wide, 31%, $1.66M. In `estate`, `fiveways`, `island` and `shortcut` the offered streets make sense on the
  map; the streets were offered there, not built or tested.
- `capital` is now too generous. Gap closed, inner lights free, roundabouts on the ring at (400,0), (0,400), (-400,0)
  and (0,-400) wins at 37% for $886k. Easy, Normal and Hard are $4.75M, $2.95M and $1.95M, so two moves earn three
  stars. Seven smaller designs around the closed gap lost, mostly on one slow route.
