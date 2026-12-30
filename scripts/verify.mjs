// The one verification command: node scripts/verify.mjs [--fast]
// Exit code 1 if anything FAILED. UNVERIFIED is reported, and is not a pass.
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import * as checks from "./checks.mjs";

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const fast = process.argv.includes("--fast");
const results = [];

function report(state, name, detail = "") {
  results.push(state);
  console.log(`${state.padEnd(10)} ${name}${detail && `: ${detail}`}`);
}

function command(name, cmd, args = [], shell = false) {
  const r = spawnSync(cmd, args, { cwd: root, encoding: "utf8", shell, maxBuffer: 1 << 28 });
  if (r.status === 77) return report("UNVERIFIED", name, `${r.stdout ?? ""}`.trim().split(/\r?\n/).at(-1) || "could not run here");
  report(r.status === 0 ? "PASSED" : "FAILED", name);
  if (r.status !== 0) console.log(`${r.stdout ?? ""}${r.stderr ?? ""}${r.error ?? ""}`.trimEnd());
}

const git = spawnSync("git", ["ls-files", "-z", "--cached", "--others", "--exclude-standard"], { cwd: root, encoding: "utf8", maxBuffer: 1 << 28 });
if (git.status !== 0) {
  console.error(`FAILED     cannot list files: ${git.stderr || git.error}`);
  process.exit(1);
}
const files = [...new Set(git.stdout.split("\0"))].filter((f) => f && existsSync(join(root, f)));

for (const name of ["json", "agents", "links", "tasks", "hygiene"]) {
  const problems = checks[name](root, files);
  report(problems.length ? "FAILED" : "PASSED", name);
  for (const p of problems) console.log(`           ${p}`);
}

const config = JSON.parse(readFileSync(join(root, "verify.config.json"), "utf8"));
const code = checks.gameCode(files);
for (const [name, check] of Object.entries(config.checks)) {
  if (fast && !config.fast.includes(name)) continue;
  if (typeof check === "string") command(name, check, [], true);
  else if (check?.skip) report("SKIPPED", name, check.skip);
  else if (code.length) report("FAILED", name, `game code exists (${code[0]}), so verify.config.json needs a command or a reason to skip`);
  else report("UNVERIFIED", name, "no game code yet");
}

if (!fast) {
  command("tooling tests", process.execPath, ["--test", "tests/tooling/*.test.mjs"]);
  const args = ["plugin", "validate", ".claude", "--strict"];
  if (spawnSync("claude", ["--version"], { shell: process.platform === "win32" }).status === 0) command("claude config", "claude", args, process.platform === "win32");
  else report("UNVERIFIED", "claude config", "the claude command is not available here");
}

const count = (s) => results.filter((r) => r === s).length;
console.log(`\n${count("PASSED")} passed, ${count("FAILED")} failed, ${count("UNVERIFIED")} unverified, ${count("SKIPPED")} skipped`);
process.exit(count("FAILED") ? 1 : 0);
