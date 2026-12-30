// Checks on the environment itself. Each takes the repository root and its files, and returns a list of problems.
import { existsSync, readFileSync } from "node:fs";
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

// Anything outside the environment's own files counts as game code.
const ENVIRONMENT = /^(\.claude|\.github|\.githooks|docs|scripts|tests\/tooling)\/|^(\.gitignore|\.gitattributes|CLAUDE\.md|README\.md|LICENSE|skills-lock\.json|verify\.config\.json)$/;
export const gameCode = (files) => files.filter((f) => !ENVIRONMENT.test(f));
