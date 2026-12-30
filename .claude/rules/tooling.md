---
paths:
  - "scripts/**"
  - ".claude/hooks/**"
  - ".githooks/**"
  - "tests/tooling/**"
---
- Node.js built-ins only. It must run on Windows and Linux, so no shell-only syntax in `.mjs` files.
- Every check has a test that proves it fails on bad input.
- A check that cannot run reports UNVERIFIED. It never reports a pass.
