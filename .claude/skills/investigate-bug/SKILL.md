---
name: investigate-bug
description: Find and fix the cause of a bug or failing test in this repository. Use when something is reported broken.
argument-hint: "[symptom]"
---

Symptom: $ARGUMENTS

1. Follow the `systematic-debugging` skill: reproduce it and find the root cause before proposing a fix.
2. If it is hard to reproduce, start a `qa-engineer` to find the shortest reliable steps.
3. Write a test that fails because of the bug, then make the smallest fix at the shared cause.
4. A small fix needs `/code-review` and `/verify-change`. If the fix changes an interface or several subsystems, treat it as a feature: `/plan-feature`.
5. A bug you cannot fix now goes under Known issues in `docs/STATUS.md`, with the steps to reproduce it.
