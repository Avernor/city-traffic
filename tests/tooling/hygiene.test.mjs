import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { hygiene } from "../../scripts/checks.mjs";

const repo = dirname(dirname(dirname(fileURLToPath(import.meta.url))));
// Git sets these inside hooks. Left in place, they would point the test's Git commands at the real repository.
for (const k of Object.keys(process.env)) if (k.startsWith("GIT_")) delete process.env[k];

const git = (cwd, ...args) => assert.equal(spawnSync("git", args, { cwd }).status, 0, args.join(" "));
const write = (root, name, content) => {
  mkdirSync(dirname(join(root, name)), { recursive: true });
  writeFileSync(join(root, name), content);
};

function folder(t, files) {
  const root = mkdtempSync(join(tmpdir(), "city-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  git(root, "init", "-q");
  for (const [name, content] of Object.entries(files)) write(root, name, content);
  return [root, Object.keys(files)];
}

// Joined at run time, so that this file holds nothing shaped like a secret.
const glue = (...parts) => parts.join("");
const SECRETS = [
  ["private key", glue("-----BEGIN ", "PRIVATE KEY-----")],
  ["private key", glue("-----BEGIN ", "RSA PRIVATE KEY-----")],
  ["private key", glue("-----BEGIN ", "OPENSSH PRIVATE KEY-----")],
  ["private key", glue("-----BEGIN ", "PGP PRIVATE KEY BLOCK-----")],
  ["AWS access key id", glue("AKIA", "A1".repeat(8))],
  ["AWS access key id", glue("ASIA", "A1".repeat(8))],
  ...[..."pousr"].map((c) => ["GitHub token", glue("gh", c, "_", "aB3".repeat(12))]),
  ["GitHub token", glue("github", "_pat_", "a".repeat(22), "_", "b".repeat(59))],
  ["Google API key", glue("AI", "za", "a-_B1".repeat(7))],
];

test("secrets are found, and named without being shown", (t) => {
  for (const [kind, secret] of SECRETS) {
    assert.deepEqual(hygiene(...folder(t, { "a.txt": `x\nkey = "${secret}"\n` })), [`a.txt: ${kind}`]);
    assert.deepEqual(hygiene(...folder(t, { "utf16.txt": Buffer.from(`\uFEFF${secret}`, "utf16le") })), [`utf16.txt: ${kind}`]);
  }
});

test(".env files are found, except the example", (t) => {
  const found = hygiene(...folder(t, { ".env": "", "a/.env.local": "", ".env.example": "", "b/.env.example": "", ".environment": "" }));
  assert.deepEqual(found, [".env: .env file", "a/.env.local: .env file"]);
});

test("generated folders are found at any depth", (t) => {
  for (const name of ["node_modules", ".godot", "Library", "Temp", "DerivedData", ".gradle", "__pycache__"]) {
    const files = { [`${name}/a`]: "", [`x/${name}/y/a`]: "", [`ok/${name}`]: "", [`${name}s/a`]: "" };
    assert.deepEqual(hygiene(...folder(t, files)), [`${name}/a: generated output (${name})`, `x/${name}/y/a: generated output (${name})`]);
  }
});

test("a link that stands in for a generated folder is found", (t) => {
  const [root] = folder(t, { "real/a": "" });
  symlinkSync(join(root, "real"), join(root, "node_modules"), "junction");
  assert.deepEqual(hygiene(root, ["node_modules"]), ["node_modules: generated output (node_modules)"]);
});

test("a file over 10 MiB is found, unless Git LFS tracks it", (t) => {
  const limit = 10 * 1024 * 1024;
  const files = { ".gitattributes": "*.psd filter=lfs diff=lfs merge=lfs -text\n", "a.psd": Buffer.alloc(limit + 1), "b.bin": Buffer.alloc(limit + 1), "c.bin": Buffer.alloc(limit) };
  assert.deepEqual(hygiene(...folder(t, files)), ["b.bin: larger than 10 MiB and not tracked by Git LFS"]);
});

test("conflict markers are found at the start of a line only", (t) => {
  const [ours, theirs] = ["<", ">"].map((c) => c.repeat(7));
  const files = { "ours.txt": `a\n${ours} HEAD\n`, "theirs.txt": `a\r\n${theirs} main\r\n`, "inline.txt": `a ${ours} HEAD\n`, "bare.txt": `${theirs}\n` };
  assert.deepEqual(hygiene(...folder(t, files)), ["ours.txt: merge conflict marker", "theirs.txt: merge conflict marker"]);
});

test("binary, empty and clean files give no problem", (t) => {
  const files = { "a.bin": Buffer.from(`\0${SECRETS[0][1]}`), "empty.txt": "", "clean.txt": "hello\n" };
  assert.deepEqual(hygiene(...folder(t, files)), []);
});

test("the staged copy is checked when it differs from the file on disk", (t) => {
  const [root, files] = folder(t, { "a.txt": SECRETS[0][1], "big.bin": Buffer.alloc(10 * 1024 * 1024 + 1) });
  git(root, "add", ".");
  for (const f of files) write(root, f, "fixed");
  assert.deepEqual(hygiene(root, files), ["a.txt: private key in the staged copy", "big.bin: larger than 10 MiB and not tracked by Git LFS"]);
  git(root, "add", ".");
  assert.deepEqual(hygiene(root, files), []);
});

test("staged files that are gone from disk are checked", (t) => {
  const [root, files] = folder(t, { ".env": "", "Library/a": "", "b.txt": SECRETS[0][1], "ok/Temp": "" });
  git(root, "add", "-f", ".");
  for (const f of files) rmSync(join(root, f));
  assert.deepEqual(hygiene(root, []), [".env: .env file", "Library/a: generated output (Library)", "b.txt: private key in the staged copy"]);
  git(root, "rm", "-rq", "--cached", ".");
  assert.deepEqual(hygiene(root, []), []);
});

test("a staged link whose target is missing is found", (t) => {
  const [root] = folder(t, {});
  mkdirSync(join(root, "real"));
  symlinkSync(join(root, "real"), join(root, "node_modules"), "junction");
  // Staged by hand, because `git add` treats a Windows junction as a folder. The hash is Git's empty blob.
  git(root, "update-index", "--add", "--cacheinfo", "120000,e69de29bb2d1d6434b8b29ae775ad8c2e48c5391,node_modules");
  rmSync(join(root, "real"), { recursive: true });
  assert.deepEqual(hygiene(root, []), ["node_modules: generated output (node_modules)"]);
});

test("the index is only read for files that are staged", (t) => {
  const [root] = folder(t, { "a.txt": SECRETS[0][1], ".env": "" });
  git(root, "add", "-f", ".");
  git(root, "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=none", "commit", "-qm", "x");
  write(root, "a.txt", "fixed");
  rmSync(join(root, ".env"));
  assert.deepEqual(hygiene(root, ["a.txt"]), []);
  // Staging the removal of a bad file must be allowed, and a staged file that matches the disk is reported once.
  git(root, "rm", "-q", "--cached", ".env");
  write(root, "b.txt", SECRETS[0][1]);
  git(root, "add", "b.txt");
  assert.deepEqual(hygiene(root, ["a.txt", "b.txt"]), ["b.txt: private key"]);
});

test("verify runs the check with and without --fast", (t) => {
  const [root] = folder(t, { "docs/a.txt": SECRETS[0][1] });
  for (const p of ["scripts", "verify.config.json"]) cpSync(join(repo, p), join(root, p), { recursive: true });
  for (const args of [[], ["--fast"]]) {
    const r = spawnSync(process.execPath, ["scripts/verify.mjs", ...args], { cwd: root, encoding: "utf8" });
    assert.equal(r.status, 1);
    assert.match(r.stdout, /FAILED {5}hygiene\n +docs\/a\.txt: private key\n/);
  }
});
