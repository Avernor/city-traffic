---
name: plan-feature
description: Turn a feature request into an agreed specification and task files. Use for new behaviour or any substantial change, before writing code.
argument-hint: "[feature]"
---

Feature: $ARGUMENTS

1. Ask the Product Owner only what changes the result. Challenge the request if a smaller one meets the need.
2. Investigate the code it touches. Use a `researcher` when that means a lot of reading.
3. Check `docs/SKILLS.md`, then `find-skills`, for skills that fit.
4. Compare two or three approaches, including the smallest, and recommend one.
5. If it adds a subsystem or changes an interface, have the `architect` draft a decision record.
6. Write one file per task, `docs/tasks/TASK-NNN-slug.md`, from `docs/tasks/TEMPLATE.md`. Each criterion must be something a command or an observation can prove.
7. Order the tasks by dependency, and give parallel ones files that do not overlap.
8. Get approval for major decisions. Then set the tasks to `ready` and add them to `docs/ROADMAP.md`.
