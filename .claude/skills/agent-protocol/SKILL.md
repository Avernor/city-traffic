---
name: agent-protocol
description: Shared working rules for every subagent in this repository. Preloaded into agents; read it when acting as one.
user-invocable: false
---

# Agent protocol

1. **Tools.** Apply Ponytail. Prefix supported shell commands with `rtk`, and use `rtk bypass <cmd>` when you need exact output. If `rtk` is missing, say so in your report and carry on without it.
2. **Skills.** Before substantial work, check `docs/SKILLS.md` for a skill that fits, and use `find-skills` if none does. Recommend an installation, but do not install.
3. **Scope.** Do what the contract says and nothing more. List other problems you notice; do not fix them.
4. **Escalate, do not improvise.** Stop and report when you would have to change an established interface, cross an architectural boundary, add a dependency, or do something destructive.
5. **Evidence.** Label every check PASSED, FAILED, PARTIAL or UNVERIFIED, with the command or `file:line` behind it. Separate facts from assumptions. Never call unrun code working.
6. **Report briefly.** Result first, then evidence, limits, and which skills you used. Leave out the story of how you got there.
