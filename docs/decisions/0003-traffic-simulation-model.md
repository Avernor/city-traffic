# 0003: Simulate every vehicle with the Intelligent Driver Model

- Status: approved by the Product Owner on 2026-12-30
- Date: 2026-12-30

## Context
Jams must emerge from drivers and roads, look believable up close, and repeat exactly.

## Alternatives
- **Cellular automata:** very cheap, but motion is jerky.
- **Queue model:** cheapest, with no visible driving. Kept as the fallback if phones cannot cope.

## Decision
- Intelligent Driver Model with capped braking, 0.2 s steps and the ballistic update with an explicit stop rule.
- Simplified MOBIL lane changes, only on roads with several lanes.
- Junctions: signals, or give way by gap acceptance. Drivers do not enter a junction they cannot leave.
- Routes are chosen at departure from smoothed travel times. A limited share of drivers reconsider, at staggered times and only for a clear gain.
- Vehicles are never teleported or silently removed. Lasting gridlock is shown and fails the rush-hour test.

## Consequences
- In a throwaway simulation, steps of 0.1, 0.2 and 0.5 s moved congestion by 0 to 5 points, most in designs with uncontrolled side junctions. The trial had no lane changes or gap acceptance, so repeat this check in milestone 2. In the same trial a green light discharged 1,620 vehicles an hour per lane.
- Junction rules must be generated for any shape the player builds. This is the hardest part of the core.
- Results must match on x86 and ARM, so the maths is restricted as described in [ARCHITECTURE.md](../ARCHITECTURE.md).
