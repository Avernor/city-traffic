// Runs the headless Godot tests. Exits with 77 when they cannot run here, which `verify` reports as UNVERIFIED.
import { spawnSync } from "node:child_process";
import { existsSync, readdirSync, statSync } from "node:fs";
import { fileURLToPath } from "node:url";

const app = fileURLToPath(new URL(".", import.meta.url));
const godot = (...args) => spawnSync("godot", ["--headless", "--path", app, ...args], { encoding: "utf8", timeout: 120_000 });

const version = godot("--version");
const library = `${app}/bin/libtraffic.linux.template_release.x86_64.so`;
const changed = (file) => statSync(file).mtimeMs;
const sources = ["native/binding.cpp", "scenarios/city.txt", ...["src", "scenarios"].flatMap((d) => readdirSync(`${app}/../core/${d}`).map((f) => `../core/${d}/${f}`))].map((f) => `${app}/${f}`);
const reason = version.status !== 0 ? "Godot 4.8 is not on PATH"
  : !existsSync(library) || sources.some((f) => changed(f) > changed(library)) ? "the extension is missing or older than its source, run node app/build.mjs linux" : "";
if (reason) {
  console.log(reason);
  process.exit(77);
}
godot("--import");
let passed = true;
for (const script of ["test.gd", "test_look.gd"]) {
  const r = godot("--script", `res://${script}`);
  const output = r.stdout + r.stderr;
  console.log(output);
  // A script error does not change Godot's exit code, so the last line of the tests must be there too.
  passed &&= r.status === 0 && output.includes("failures: 0") && !output.includes("SCRIPT ERROR");
}
process.exit(passed ? 0 : 1);
