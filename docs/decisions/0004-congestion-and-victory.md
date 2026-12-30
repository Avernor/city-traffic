# 0004: Congestion as lost travel time, judged by a rush-hour test

- Status: proposed
- Date: 2026-12-30

## Context
The metric must be explainable and hard to cheat. A win has to last, not happen for a moment.

## Alternatives
- **Average speed or share of stopped vehicles:** easy to read, but in the trial a player who demolished two access roads scored as well as the best honest design.
- **Judging the live simulation:** lets players win by editing at a lucky moment.

## Decision
`congestion = 100 * (1 - sum(T0) / sum(T))` over every trip scheduled in the measured period.
- `T0` is the trip's empty-road time in the original network, stored in the scenario.
- `T` runs from the scheduled departure to arrival, including queues outside the map. Unfinished trips count time spent plus the shortest possible remainder. `T` is never below `T0`.

The rush-hour test starts empty, warms up for 10 simulated minutes and measures 15, always with the same trips. A win needs all of:
1. Congestion at or below the target in each third of the period.
2. At least 95% of the trips due to have finished did finish.
3. Every required route is connected.
4. No single route more than 15 points above the target.

The budget limits the finished design (its cost compared with the original network), so undo and further attempts are free.

## Consequences
Trial on one signalised junction, 1,540 trips an hour:

| Design | Congestion | Worst route | Arrived | Average-speed metric |
| :- | -: | -: | -: | -: |
| Start | 80 | 87 | 79% | 84 |
| Two lanes and retimed signal | 32 | 34 | 100% | 34 |
| Cheat: demolish two access roads, all green to the rest | 99, disconnected | 100 | 51% | 34 |
| Cheat: entry roads slowed to 5 km/h | 85 | 91 | 70% | 86 |
| Cheat: two roads starved of green | 76 | 89 | 68% | 88 |

- Red lights alone gave 29 to 41 on nearly empty roads, so each target comes from played solutions, never from a fixed 25%.
- Rule 1 and the limits in rules 2 and 4 are untested.
