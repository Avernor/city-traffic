# 0004: Congestion as lost travel time, judged by a rush-hour test

- Status: proposed. The Product Owner approved the rush-hour test and the finished-design budget on 2026-12-30; the formula and the four win rules are still open
- Date: 2026-12-30

## Context
The metric must be explainable and hard to cheat. A win has to last, not happen for a moment.

## Alternatives
- **Average speed or share of stopped vehicles:** easy to read, but in the trial a player who demolished two access roads and gave the rest all the green scored 34, level with the best honest design.
- **Judging the live simulation:** lets players win by editing at a lucky moment.

## Decision
`congestion = 100 * (1 - sum(T0) / sum(T))` over every trip scheduled in the measured period.
- `T0` is the trip's empty-road time in the original network, stored in the scenario.
- `T` runs from the scheduled departure to arrival, including queues outside the map. `T` is never below `T0`.

The rush-hour test starts empty, warms up for 10 simulated minutes and measures trips scheduled in the next 15, always the same ones. Demand then keeps flowing for up to 15 more minutes while the measured trips finish. A win needs all of:
1. Congestion at or below the target in each third of the period, by scheduled departure.
2. Every measured trip arrives before the test ends.
3. Every required route is connected. The editor shows this at once, before a test.
4. No route's average delay per trip exceeds the scenario's limit in seconds, set from played solutions.

The budget limits the finished design (its cost compared with the original network), so undo and further attempts are free.

## Consequences
Trial on one signalised junction, 1,540 trips an hour:

| Design | Congestion | Worst route, delay per trip | Arrived | Average-speed metric |
| :- | -: | -: | -: | -: |
| Start | 88 | 811 s | 94% | 83 |
| Two corner bypasses | 65 | 164 s | 100% | 59 |
| Two lanes at the junction | 40 | 42 s | 100% | 40 |
| Two lanes and retimed signal | 34 | 34 s | 100% | 34 |
| Cheat: demolish two access roads, all green to the rest | 92, disconnected | 1,305 s | 52% | 34 |
| Cheat: entry roads slowed to 5 km/h | 90 | 1,305 s | 87% | 86 |
| Cheat: two roads starved of green | 89 | 1,299 s | 65% | 88 |

- Delays of trips that never arrived are cut off at the end of the test, so the real figures are worse.
- The ranking of honest designs and the failure of every cheat held for three demand seeds.
- Red lights alone gave 21 to 41 on nearly empty roads, so each target comes from played solutions, never from a fixed 25%.
- Widening beat every other fix here. The prototype scenario needs land and cost limits so that it is not the only answer.
- An earlier version stopped measuring after 15 minutes and guessed the rest of unfinished trips. Independent review showed that a growing jam could pass it.
- The three trial scripts are throwaway and not in this repository.
