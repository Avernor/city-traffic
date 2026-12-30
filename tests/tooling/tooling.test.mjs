import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { danger } from "../../.claude/hooks/pre-bash.mjs";
import * as checks from "../../scripts/checks.mjs";

const repo = dirname(dirname(dirname(fileURLToPath(import.meta.url))));

function folder(t, files) {
  const root = mkdtempSync(join(tmpdir(), "city-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  for (const [name, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, name)), { recursive: true });
    writeFileSync(join(root, name), text);
  }
  return [root, Object.keys(files)];
}

// Git sets these inside hooks. Left in place, they would point the test's Git commands at the real repository.
const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !k.startsWith("GIT_")));
const git = (cwd, ...args) => spawnSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", ...args], { cwd, env, encoding: "utf8" });

test("guard asks before destructive Git commands", () => {
  for (const c of [
    "git push --force", "git push -f origin main", "rtk git push --force-with-lease", "git push origin +main", "git push origin :old",
    "git push --delete origin old", "git -C sub push -uf origin main", "cd x && git reset --hard HEAD~1", "rtk bypass git clean -fd", "git branch -D x",
    "git checkout -- .", "git checkout .", "git restore src", "git stash drop", "git worktree remove --force x", "git commit --no-verify -m x",
    "git commit -nm x", 'git push "--force"', "git status\ngit push -f", "git push origin main \\\n  --force",
  ]) assert.ok(danger(c), c);
});

test("guard leaves ordinary commands alone", () => {
  for (const c of [
    "git push -u origin main", "git push origin fix-d", "git reset HEAD~1", "git clean -n", "git branch -d x", "git checkout -b x", "git checkout main",
    "git restore --staged a", "git stash", "git worktree remove x", 'git commit -m "stop git push --force"', "git commit -am x", "git log --format=%H",
    "echo git push --force", "npm run clean -f", "git diff main...feature -- a.txt",
  ]) assert.equal(danger(c), null, c);
});

test("guard hook asks through its JSON output", () => {
  const out = execFileSync(process.execPath, [join(repo, ".claude/hooks/pre-bash.mjs")], {
    input: JSON.stringify({ tool_name: "Bash", tool_input: { command: "git push --force" } }), encoding: "utf8",
  });
  assert.equal(JSON.parse(out).hookSpecificOutput.permissionDecision, "ask");
});

test("json check finds a broken file", (t) => {
  assert.equal(checks.json(...folder(t, { "a.json": "{", "b.json": "{}" })).length, 1);
});

test("agents check requires the mandatory skills", (t) => {
  const skill = (n) => `---\nname: ${n}\ndescription: d\n---\n`;
  const base = { ".claude/skills/ponytail/SKILL.md": skill("ponytail"), ".claude/skills/agent-protocol/SKILL.md": skill("agent-protocol") };
  const agent = (skills) => `---\nname: a\ndescription: d\nskills:\n${skills.map((s) => `  - ${s}\n`).join("")}---\n`;
  assert.deepEqual(checks.agents(...folder(t, { ...base, ".claude/agents/a.md": agent(["ponytail", "agent-protocol"]) })), []);
  assert.equal(checks.agents(...folder(t, { ...base, ".claude/agents/a.md": agent(["agent-protocol"]) })).length, 1);
  assert.equal(checks.agents(...folder(t, { ...base, ".claude/agents/a.md": agent(["ponytail", "agent-protocol", "ghost"]) })).length, 1);
  assert.equal(checks.agents(...folder(t, { ".claude/skills/x/SKILL.md": skill("y") })).length, 1);
});

test("links check finds a missing target", (t) => {
  assert.deepEqual(checks.links(...folder(t, { "docs/a.md": "[b](b.md#x) [web](https://x.y) [gone](gone.md) `[code](no.md)`", "docs/b.md": "" })), ["docs/a.md: broken link gone.md"]);
});

test("tasks check enforces the contract and the definition of done", (t) => {
  const names = ["Objective", "Context", "Scope", "Non-goals", "Constraints", "Dependencies", "Files", "Tools and skills", "Acceptance criteria", "Verification", "Deliverables"];
  const task = (status, criteria, results, skip) => `---\nid: TASK-001\nstatus: ${status}\n---\n${names.filter((n) => n !== skip).map((n) => `## ${n}\n${n === "Acceptance criteria" ? criteria : "text"}\n`).join("")}## Results\n${results}\n`;
  const run = (text) => checks.tasks(...folder(t, { "docs/tasks/TASK-001-x.md": text }));
  const good = "Review: PASSED at abc1234\nVerification: PASSED";
  assert.deepEqual(run(task("done", "- [x] a", good)), []);
  assert.deepEqual(run(task("ready", "- [ ] a", "Review: pending")), []);
  assert.equal(run(task("ready", "- [ ] a", good, "Non-goals")).length, 1);
  assert.equal(run(task("done", "- [ ] a", good)).length, 1);
  assert.equal(run(task("done", "- [x] a", "Review: PASSED\nVerification: PASSED")).length, 1);
  assert.equal(run(task("done", "- [x] a", "Review: PASSED at abc1234\nVerification: PARTIAL")).length, 1);
  assert.equal(run(task("finished", "- [x] a", good)).length, 1);
});

test("empty project checks fail as soon as game code exists", (t) => {
  const [root] = folder(t, { "verify.config.json": JSON.stringify({ fast: ["lint"], checks: { lint: null } }) });
  cpSync(join(repo, "scripts"), join(root, "scripts"), { recursive: true });
  git(root, "init", "-q");
  const verify = () => spawnSync(process.execPath, ["scripts/verify.mjs", "--fast"], { cwd: root, env, encoding: "utf8" });
  const before = verify();
  assert.equal(before.status, 0, before.stdout + before.stderr);
  assert.match(before.stdout, /UNVERIFIED lint/);
  mkdirSync(join(root, "src"));
  writeFileSync(join(root, "src/game.txt"), "x");
  const after = verify();
  assert.equal(after.status, 1);
  assert.match(after.stdout, /FAILED {5}lint/);
});

test("a command that exits with 77 is UNVERIFIED, not a pass or a failure", (t) => {
  const [root] = folder(t, { "cannot.mjs": 'console.log("no Godot here"); process.exit(77);' });
  cpSync(join(repo, "scripts"), join(root, "scripts"), { recursive: true });
  writeFileSync(join(root, "verify.config.json"), JSON.stringify({ fast: ["unit"], checks: { unit: "node cannot.mjs" } }));
  git(root, "init", "-q");
  const r = spawnSync(process.execPath, ["scripts/verify.mjs", "--fast"], { cwd: root, env, encoding: "utf8" });
  assert.equal(r.status, 0, r.stdout);
  assert.match(r.stdout, /UNVERIFIED unit: no Godot here/);
});

test("pre-push refuses rewrites and deletions, and allows normal pushes", (t) => {
  const [root] = folder(t, {});
  const work = join(root, "work");
  git(root, "init", "-q", "--bare", "remote.git");
  git(root, "init", "-q", "-b", "main", "work");
  git(work, "remote", "add", "origin", join(root, "remote.git"));
  git(work, "config", "core.hooksPath", join(repo, ".githooks"));
  const commit = (m) => assert.equal(git(work, "-c", "core.hooksPath=none", "commit", "-q", "--allow-empty", "-m", m).status, 0);
  commit("one");
  assert.equal(git(work, "push", "-q", "origin", "main").status, 0);
  commit("two");
  assert.equal(git(work, "push", "-q", "origin", "main").status, 0);
  git(work, "reset", "-q", "--soft", "HEAD~1");
  commit("rewritten");
  assert.notEqual(git(work, "push", "-q", "--force", "origin", "main").status, 0);
  assert.notEqual(git(work, "push", "-q", "origin", ":main").status, 0);
});
