// Checks on the environment itself. Each takes the repository root and its files, and returns a list of problems.
import { spawnSync } from "node:child_process";
import { existsSync, lstatSync, readFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";

const read = (root, file) => readFileSync(join(root, file), "utf8");

export function frontmatter(text) {
  const block = text.match(/^---\r?\n([\s\S]*?)\r?\n---/)?.[1];
  if (block === undefined) return null;
  const data = {};
  let key;
  for (const line of block.split(/\r?\n/)) {
    const pair = line.match(/^([\w-]+):\s*(.*)$/);
    const item = line.match(/^\s+-\s+(.+)$/);
    if (pair) data[(key = pair[1])] = pair[2];
    else if (item && key) data[key] = [].concat(data[key] || [], item[1].replace(/^"|"$/g, ""));
  }
  return data;
}

export function json(root, files) {
  return files.filter((f) => f.endsWith(".json")).flatMap((f) => {
    try { JSON.parse(read(root, f)); return []; } catch (e) { return [`${f}: ${e.message}`]; }
  });
}

export function agents(root, files) {
  const skills = new Set(files.map((f) => f.match(/^\.claude\/skills\/([^/]+)\/SKILL\.md$/)?.[1]).filter(Boolean));
  const problems = [];
  for (const file of files) {
    const skill = file.match(/^\.claude\/skills\/([^/]+)\/SKILL\.md$/)?.[1];
    const agent = file.match(/^\.claude\/agents\/([^/]+)\.md$/)?.[1];
    if (!skill && !agent) continue;
    const data = frontmatter(read(root, file));
    if (data?.name !== (skill ?? agent)) problems.push(`${file}: name must be "${skill ?? agent}"`);
    if (!data?.description) problems.push(`${file}: description is missing`);
    if (!agent) continue;
    const loaded = [].concat(data?.skills ?? []);
    if (!loaded.some((s) => s.startsWith("ponytail"))) problems.push(`${file}: must preload a ponytail skill`);
    if (agent !== "technical-lead" && !loaded.includes("agent-protocol")) problems.push(`${file}: must preload agent-protocol`);
    for (const s of loaded) if (!skills.has(s)) problems.push(`${file}: preloads "${s}", which does not exist`);
  }
  return problems;
}

export function links(root, files) {
  return files.filter((f) => f.endsWith(".md") && !f.startsWith(".claude/skills/")).flatMap((f) => {
    const text = read(root, f).replace(/```[\s\S]*?```|`[^`\n]*`/g, "");
    return [...text.matchAll(/\]\(([^)\s]+)\)/g)]
      .map((m) => m[1].split("#")[0])
      .filter((t) => t && !/^[a-z]+:/i.test(t) && !existsSync(join(root, dirname(f), decodeURI(t))))
      .map((t) => `${f}: broken link ${t}`);
  });
}

const SECTIONS = ["Objective", "Context", "Scope", "Non-goals", "Constraints", "Dependencies", "Files", "Tools and skills", "Acceptance criteria", "Verification", "Deliverables", "Results"];
const STATUSES = ["draft", "ready", "in-progress", "review", "blocked", "done"];

export function tasks(root, files) {
  const problems = [];
  const ids = new Map();
  for (const file of files.filter((f) => /^docs\/tasks\/TASK-/.test(f))) {
    const text = read(root, file).replace(/\r/g, "").replace(/<!--[\s\S]*?-->/g, "");
    const data = frontmatter(text) ?? {};
    const id = basename(file).match(/^TASK-\d{3,}(?=[-.])/)?.[0];
    if (!id || data.id !== id) problems.push(`${file}: file name and id must match, like TASK-001-slug.md`);
    if (ids.has(id)) problems.push(`${file}: ${id} is also used by ${ids.get(id)}`);
    ids.set(id, file);
    if (!STATUSES.includes(data.status)) problems.push(`${file}: status must be one of ${STATUSES.join(", ")}`);
    if (data.status === "draft") continue;
    const body = Object.fromEntries(text.split(/^## /m).slice(1).map((s) => [s.split("\n")[0].trim(), s.split("\n").slice(1).join("\n").trim()]));
    for (const s of SECTIONS) if (!body[s]) problems.push(`${file}: section "${s}" is missing or empty`);
    if (data.status !== "done") continue;
    if (/- \[ \]/.test(body["Acceptance criteria"] ?? "")) problems.push(`${file}: done, but a criterion is unchecked`);
    if (!/^Review: PASSED\b.*\b[0-9a-f]{7,40}\b/m.test(body.Results ?? "")) problems.push(`${file}: done needs "Review: PASSED" with the reviewed commit`);
    if (!/^Verification: PASSED\b/m.test(body.Results ?? "")) problems.push(`${file}: done needs "Verification: PASSED"`);
  }
  return problems;
}

const MAX_BYTES = 10 * 1024 * 1024;
const GENERATED = new Set(["node_modules", ".godot", "Library", "Temp", "DerivedData", ".gradle", "__pycache__"]);
const CONTENT = [
  ["private key", /-----BEGIN [A-Z0-9 ]*PRIVATE KEY( BLOCK)?-----/],
  ["AWS access key id", /(AKIA|ASIA)[A-Z0-9]{16}/],
  ["GitHub token", /gh[pousr]_\w{36}|github_pat_\w{82}/],
  ["Google API key", /AIza[\w-]{35}/],
  ["merge conflict marker", /^(<{7}|>{7}) /m],
];

function contentProblems(bytes) {
  // Windows PowerShell writes UTF-16, whose zero bytes would otherwise make it look binary.
  const utf16 = bytes[0] === 0xff && bytes[1] === 0xfe;
  if (!utf16 && bytes.subarray(0, 8000).includes(0)) return [];
  const text = bytes.toString(utf16 ? "utf16le" : "utf8");
  return CONTENT.filter(([, pattern]) => pattern.test(text)).map(([kind]) => kind);
}

export function hygiene(root, files) {
  const git = (args, input) => spawnSync("git", args, { cwd: root, input, maxBuffer: 1 << 28 }).stdout ?? Buffer.alloc(0);
  const changed = (...args) => git(["diff", "--name-only", "-z", ...args]).toString().split("\0").filter(Boolean);
  const staged = changed("--cached", "--diff-filter=d");
  const problems = [];
  const large = new Set();
  // A staged file enters the commit even when it is gone from disk, so it may be missing from the list and have no stat.
  for (const file of new Set([...files, ...staged])) {
    const stat = lstatSync(join(root, file), { throwIfNoEntry: false });
    const parts = file.split("/");
    // A link or submodule can stand in for a folder, so only a regular file's own name is exempt.
    const generated = (!stat || stat.isFile() ? parts.slice(0, -1) : parts).find((p) => GENERATED.has(p));
    if (generated) problems.push(`${file}: generated output (${generated})`);
    if (/^\.env(\.|$)/i.test(basename(file)) && basename(file) !== ".env.example") problems.push(`${file}: .env file`);
    if (!stat?.isFile()) continue;
    if (stat.size > MAX_BYTES) large.add(file);
    else problems.push(...contentProblems(readFileSync(join(root, file))).map((kind) => `${file}: ${kind}`));
  }
  // A commit takes the staged copy, which can still hold what was already removed from the file on disk.
  const unstaged = new Set(changed());
  for (const file of staged.filter((f) => unstaged.has(f))) {
    const bytes = git(["cat-file", "blob", `:${file}`]);
    if (bytes.length > MAX_BYTES) large.add(file);
    else problems.push(...contentProblems(bytes).map((kind) => `${file}: ${kind} in the staged copy`));
  }
  if (large.size) {
    // Output is path, attribute, value for each file. If Git fails, every large file is a problem.
    const attributes = git(["check-attr", "-z", "--stdin", "filter"], [...large].join("\0")).toString().split("\0");
    [...large].forEach((file, i) => {
      if (attributes[i * 3 + 2] !== "lfs") problems.push(`${file}: larger than 10 MiB and not tracked by Git LFS`);
    });
  }
  return problems;
}

// Anything outside the environment's own files counts as game code.
const ENVIRONMENT = /^(\.claude|\.github|\.githooks|docs|scripts|tests\/tooling)\/|^(\.gitignore|\.gitattributes|CLAUDE\.md|README\.md|LICENSE|skills-lock\.json|verify\.config\.json)$/;
export const gameCode = (files) => files.filter((f) => !ENVIRONMENT.test(f));
