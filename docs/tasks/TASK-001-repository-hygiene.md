---
id: TASK-001
status: done
owner: implementer
---
# TASK-001: Repository hygiene check

<!-- status: draft, ready, in-progress, review, blocked or done. `verify` checks these sections, and that a done task has a review and a verification. -->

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
- [x] A file larger than 10 MiB is a problem unless Git LFS tracks it (`git check-attr filter`)
- [x] Any path with a folder named `node_modules`, `.godot`, `Library`, `Temp`, `DerivedData`, `.gradle` or `__pycache__` is a problem
- [x] A private key block, an AWS access key id, a GitHub token, a Google API key, or an `.env` file other than `.env.example` is a problem
- [x] A line starting with `<<<<<<< ` or `>>>>>>> ` in a text file is a problem
- [x] Binary files, an empty file and a clean text file give no problem
- [x] `verify` and `verify --fast` both run the check, and pass on this repository
- [x] Each rule has a test that fails without it

## Verification
`node scripts/verify.mjs`, plus independent attempts by the reviewer and the QA engineer to get each kind of file past the check.

## Deliverables
One branch with focused commits, and a short report.

## Results
Review: PASSED at 9029025, by an agent that did not write it. The first review, at 9471b3c, was sent back.
Verification: PASSED on Linux with `node scripts/verify.mjs`. QA tested 9471b3c with 85 scenarios through real commits; the reviewer repeated QA's failing cases on 9029025.

The reviewer and QA independently found the same fault in the first version: a staged `.env` that was then deleted from disk got past the hook. It was fixed, along with a slowdown when many files are modified.

Known limits:
- `verify` stops with a stack trace, and blocks the commit, if a staged folder was replaced by a file of the same name.
- A staged link named like a cache folder passes if the link is then deleted from disk.
- A large file whose Git LFS filter is not active passes, because the check reads the attribute.
- Secrets inside binary files, or in UTF-16 text without a byte-order mark, are not found.
