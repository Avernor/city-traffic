---
name: perf-check
description: Measure performance against a baseline or budget. Use when something feels slow, or before accepting a change to a hot path.
argument-hint: "[scenario]"
---

Scenario: $ARGUMENTS

1. Without a runnable build there is nothing to measure: say so and stop.
2. Start the `performance-specialist` with the scenario, the target device and the commit to compare with.
3. Keep the baseline in `docs/performance.md`: scenario, device, commit, median and spread.
4. Agree a budget with the Product Owner, then set the `performance` check in `verify.config.json`.
5. Accept an optimisation only when the measured gain is larger than the spread.
