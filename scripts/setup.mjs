// Enables the Git hooks and reports the real state of the mandatory tools. Runs at session start and by hand.
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const run = (cmd, ...args) => spawnSync(cmd, args, { cwd: root, encoding: "utf8", timeout: 5000 });
const say = (ok, name, text) => console.log(`${ok ? "OK     " : "MISSING"} ${name}: ${text}`);

console.log("City Traffic development environment");

const current = run("git", "config", "--local", "core.hooksPath").stdout?.trim();
if (!current) run("git", "config", "--local", "core.hooksPath", ".githooks");
const hooks = run("git", "config", "core.hooksPath").stdout?.trim();
say(hooks === ".githooks", "Git hooks", hooks === ".githooks" ? "enabled" : `core.hooksPath is "${hooks}", left as it is; the hooks here do not run`);

for (const skill of ["ponytail", "find-skills"]) {
  const ok = existsSync(join(root, ".claude/skills", skill, "SKILL.md"));
  say(ok, skill, ok ? "project skill present" : "restore it from Git: .claude/skills");
}

const version = run("rtk", "--version");
const real = version.status === 0 && run("rtk", "gain").status === 0; // another program is also called rtk
say(real, "RTK", real
  ? `${version.stdout.trim()}. Prefix commands with rtk if hooks do not run in this session`
  : "tell the user. Install (Git Bash on Windows): curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/v1.4.0/install.sh | RTK_VERSION=v1.4.0 RTK_EDITION=oss sh  then put ~/.local/bin on PATH");
