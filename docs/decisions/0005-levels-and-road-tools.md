# 0005: Levels, stars and road tools

- **Status:** Accepted on the Technical Lead's judgement, at the Product Owner's request to "continue without my input" (2026-12-30). Any of it can be changed after the Product Owner has played.
- **Date:** 2026-12-30

## Context
The game needs all road tools and at least 50 levels, each with several ways to win, and a reason to play a level again.

## Decision
1. **A level is a problem, not a map.** Each level names the tools that may be used. Leaving tools out makes a puzzle of a map that would otherwise be solved by widening.
2. **Stars are the budgets.** The winning design's cost decides: within the Easy budget one star, Normal two, Hard three, whatever difficulty was chosen. So a win is never the end of a level: a cheaper idea is worth another try.
3. **Three unsolved levels are open at a time,** so that nobody is stuck behind one level.
4. **A roundabout is one junction to the player and a ring of one-way roads to the traffic.** No special driving rules are needed: cars on the ring have priority because the ring is the main road.
5. **Bridges cost three times a road and tunnels five times.** A tunnel also passes under houses. Ends slope over 20 m, so a crossing needs at least 60 m.
6. **A dead-end road never takes priority away from another road.** Otherwise a cheap stub would be a cheat.
7. **Budgets come from a search.** A program tries thousands of designs per level. Hard is about a quarter above the cheapest way it knows.
8. **Unfinished roads are saved** per level, so that a big level can be played over days.

## Alternatives considered
- **Stars for low congestion:** rewards spending more, which is dull, and conflicts with the budget rule in 0004.
- **All tools in every level:** the search showed that one tool then solves most maps.

## Consequences
New levels must be run through the search tool. Its stored designs are tests: a change in the traffic model that breaks a level is noticed.
