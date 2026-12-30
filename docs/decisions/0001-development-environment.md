# 0001: Development environment

- Status: requested by the Product Owner on 2026-12-30; the choices below are the Technical Lead's and open to change
- Date: 2026-12-30

## Context
The Product Owner asked for a repository-driven, multi-agent environment with Ponytail, RTK and Find Skills mandatory, independent review, and automated enforcement. The repository was empty and no engine is chosen. Sessions may run on Windows, in the cloud, or as project threads, and project threads do not run a repository's hooks or permission rules.

## Alternatives
- **Install Ponytail as a plugin.** Its hooks inject the rules, but repository-declared marketplaces are not added in cloud sessions. Rejected as the main route; it can still be installed personally.
- **RTK's default edition.** Contains a component under the Business Source License. The Apache-2.0 edition has the command filters and the hook, which is all we use.
- **Write tooling in Bash or Python.** Node.js runs the same on Windows and Linux and has a test runner built in.
- **Pick lint and test tools now.** They depend on the engine, so this would be guessing.

## Decision
- Commit the skills to the repository at pinned versions. Preload `ponytail` into every agent definition.
- Use RTK 1.4.0, Apache-2.0 edition, through one hook that also guards destructive Git commands.
- One dependency-free command, `node scripts/verify.mjs`, runs in the Git hook, in CI and by hand.
- The project's own checks are slots in `verify.config.json`. An empty slot reports UNVERIFIED, and becomes a FAILURE as soon as game code is committed, so nobody can forget to fill it.
- Implementers work in Git worktrees that branch from the local `HEAD`.
- The main session keeps Claude Code's own system prompt and reads the Technical Lead role, rather than having the role replace that prompt.

## Consequences
- Rules reach every kind of session. Hooks do not reach project threads, where the Git hooks and CI are the enforcement.
- The guard hook catches ordinary destructive commands. It is not a security boundary: a command hidden inside a script or `bash -c` gets past it.
- Updating a third-party skill is a deliberate step.
