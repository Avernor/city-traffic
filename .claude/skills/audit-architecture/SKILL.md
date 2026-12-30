---
name: audit-architecture
description: Check that the code still matches docs/ARCHITECTURE.md and the decision records. Use at milestones, or when changes keep getting harder.
---

1. Start the `architect` to compare the real dependencies with `docs/ARCHITECTURE.md` and `docs/decisions/`.
2. Run `/ponytail-audit` for bloat, risk and missing tests, and `/ponytail-debt` for shortcuts left behind.
3. Sort the findings: the code is wrong (create a task), the document is wrong (fix it), or the decision no longer fits (new decision record).
4. For each boundary that was broken, add an automatic check so that it cannot break silently again.
