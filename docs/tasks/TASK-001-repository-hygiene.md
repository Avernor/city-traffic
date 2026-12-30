---
id: TASK-001
status: in-progress
owner: implementer
---
# TASK-001: Repository hygiene check

<!-- status: in-progress, ready, in-progress, review, blocked or done. `verify` checks these sections, and that a done task has a review and a verification. -->

## Objective
`verify` fails when a secret, an oversized file, generated output or a merge conflict marker is about to enter the repository.

## Context
The repository is public and game projects attract large assets and engine caches. `scripts/verify.mjs` runs each function named in its list from `scripts/checks.mjs`, passing the root and the file list, and expects an array of problem strings. This task is also the trial run of the delegate, review and verify workflow.

## Scope
Add an exported `hygiene(root, files)` to `scripts/checks.mjs`, add it to the list in `scripts/verify.mjs`, and test it in a new file.

## Non-goals
- No configuration file, no dependency, no scan of Git history.
- No change to the other checks.

## Constraints
- Node.js built-ins only. Works on Windows and Linux.
- Binary and large files are not read as text.
- A problem message names the file and the kind of secret, never the secret itself.

## Dependencies
None.

## Files
`scripts/checks.mjs`, `scripts/verify.mjs`, `tests/tooling/hygiene.test.mjs`. No others.

## Tools and skills
Ponytail, RTK. No other skill in `docs/SKILLS.md` applies.

## Acceptance criteria
- [ ] A file larger than 10 MiB is a problem unless Git LFS tracks it (`git check-attr filter`)
- [ ] Any path with a folder named `node_modules`, `.godot`, `Library`, `Temp`, `DerivedData`, `.gradle` or `__pycache__` is a problem
- [ ] A private key block, an AWS access key id, a GitHub token, a Google API key, or an `.env` file other than `.env.example` is a problem
- [ ] A line starting with `<<<<<<< ` or `>>>>>>> ` in a text file is a problem
- [ ] Binary files, an empty file and a clean text file give no problem
- [ ] `verify` and `verify --fast` both run the check, and pass on this repository
- [ ] Each rule has a test that fails without it

## Verification
`node scripts/verify.mjs`, plus independent attempts by the reviewer and the QA engineer to get each kind of file past the check.

## Deliverables
One branch with focused commits, and a short report.

## Results
Review: pending
Verification: pending
