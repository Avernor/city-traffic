---
id: TASK-002
status: done
owner: technical-lead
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
- [x] The traffic behaviour checks in [ROADMAP.md](../ROADMAP.md) pass as automated tests
- [x] The same scenario gives the same checksum twice, and on x86 and ARM
- [x] Every trip in an uncongested scenario arrives, and no vehicle disappears in any test
- [x] Vehicles never overlap in a lane, run a red light, or enter a junction they cannot leave
- [x] Congestion results at 0.1, 0.2 and 0.5 s steps are compared and recorded
- [x] Benchmark time per step is recorded for 500, 1,000 and 1,500 vehicles

## Verification
`node scripts/verify.mjs`, then an independent reviewer and a QA run on the actual branch.

## Deliverables
Pull request with the core, tests, runner and recorded benchmark.

## Results
Review: PASSED on cbd3db7, after a first review of bf32682 failed it. The small changes after cbd3db7 are the ones that review asked for.
Verification: PASSED. `verify` on Linux, and CI on x86, ARM and Windows. Godot tests of `app/` are UNVERIFIED there.

Measured on 2026-12-30 with `traffic_bench` on one server (Xeon 2.3 GHz, one thread), whose speed varied by up to 60% between runs. The core has not run on a phone yet. The trial loop of [TASK-003](TASK-003-phone-trials.md) took about twice as long on the reference phone as on a server.

| Vehicles | Average per step | 99% of steps within |
| -: | -: | -: |
| 500 | 0.045 ms | 0.08 ms |
| 1,000 | 0.077 ms | 0.13 ms |
| 1,500 | 0.108 ms | 0.18 ms |

Congestion with the formula of decision 0004, average of five demand seeds:

| Design | 0.1 s steps | 0.2 s | 0.5 s |
| :- | -: | -: | -: |
| Crossing, signal, one lane | 86.6 | 86.9 | 87.3 |
| Crossing, signal, two lanes | 36.9 | 36.6 | 37.4 |
| Crossing, give way, one lane | 40.0 | 37.4 | 66.2 |
| Crossing, give way, two lanes | 9.8 | 10.3 | 12.0 |
| Town | 38.4 | 41.3 | 35.1 |
| Grid, signals, two lanes | 55.6 | 55.7 | 55.6 |
| Grid, give way, one lane | 12.3 | 12.3 | 13.1 |

0.2 s stays within 5 points of 0.1 s. 0.5 s does not: a give-way crossing close to its capacity gets 26 points worse. Keep 0.2 s.

- A green light discharges 1,618 to 1,842 vehicles an hour per lane, depending on the step (1,649 at 0.2 s).
- Side-road drivers accept gaps from 6.1 s (turning right) and 6.9 s (turning left) with a 50 km/h main road.

The first review and QA run (commit bf32682) failed it: a fork with both front cars in the wrong lane jammed for good, cars overlapped after some lane changes, red lights were run at 90 km/h, and cars stopped instantly on very short entry roads. Each fault now has a test. Still open: [known limits](../../core/README.md).
