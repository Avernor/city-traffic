---
id: TASK-002
status: ready
owner: unassigned
---
# TASK-002: Traffic core without graphics

## Objective
A C++ library that loads a small road network, runs traffic on it repeatably and reports what happened (roadmap milestone 2).

## Context
[ARCHITECTURE.md](../ARCHITECTURE.md), decisions [0002](../decisions/0002-engine-and-language.md) and [0003](../decisions/0003-traffic-simulation-model.md). No game code exists yet. The trial code behind the decisions is throwaway: do not port it.

## Scope
- Network with nodes, straight or multi-point roads, one or two lanes per direction, and junction control by signal or give way. Lane connections and conflicts are derived from it.
- Vehicles: Intelligent Driver Model, simplified MOBIL, routes, entry queues, gridlock detection.
- Versioned scenario file with network, demand and required routes.
- A command-line runner, a benchmark and unit tests. Wire format, lint, architecture, unit, build and performance into `verify.config.json`.

## Non-goals
Godot code, congestion formula and win rules (milestone 3), editing commands and costs (milestone 5), roundabouts, trucks, curves drawn by the player.

## Constraints
- The core never includes, links or mentions Godot. An automated check enforces it.
- The repeatability rules in ARCHITECTURE.md.
- No third-party library without the Product Owner's approval.

## Dependencies
Decisions 0002 and 0003 (approved). `verify.config.json` and CI belong to the environment thread: agree changes with it first.

## Files
`core/`, its tests, `verify.config.json`, `.github/workflows/verify.yml`.

## Tools and skills
`ponytail`, `rtk`, `find-skills`, `systematic-debugging`.

## Acceptance criteria
- [ ] The traffic behaviour checks in [ROADMAP.md](../ROADMAP.md) pass as automated tests
- [ ] The same scenario gives the same checksum twice, and on x86 and ARM
- [ ] Every trip in an uncongested scenario arrives, and no vehicle disappears in any test
- [ ] Vehicles never overlap in a lane, run a red light, or enter a junction they cannot leave
- [ ] Congestion results at 0.1, 0.2 and 0.5 s steps are compared and recorded
- [ ] Benchmark time per step is recorded for 500, 1,000 and 1,500 vehicles

## Verification
`node scripts/verify.mjs`, then an independent reviewer and a QA run on the actual branch.

## Deliverables
Pull request with the core, tests, runner and recorded benchmark.

## Results
Review: pending
Verification: pending
