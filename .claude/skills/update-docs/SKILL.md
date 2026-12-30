---
name: update-docs
description: Bring the project documents in line with what is now true. Use after integrating work or making a decision.
---

Change only the document that owns the fact, and link to it from elsewhere:

| What changed | Where |
| :- | :- |
| Product goals or scope, once the Product Owner agrees | `docs/VISION.md` |
| Subsystems, interfaces, boundaries | `docs/ARCHITECTURE.md` |
| A decision and its reasons | new file in `docs/decisions/`; mark the old one superseded |
| Priorities and milestones | `docs/ROADMAP.md` |
| Current state, blockers, next steps | `docs/STATUS.md` |
| Skills | `docs/SKILLS.md` |
| Rules and commands every agent needs | `CLAUDE.md`, kept short |

Delete what is no longer true. Write facts, and label assumptions. Then run `node scripts/verify.mjs --fast`.
