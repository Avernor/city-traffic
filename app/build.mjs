// Builds the app: node app/build.mjs linux | android [--bundle]
// Needs Godot 4.8, SCons and CMake on PATH. Android also needs ANDROID_HOME, JAVA_HOME, Godot's export templates and a keystore (app/README.md).
import { spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, utimesSync, writeFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const GODOT_CPP = "7d69bf214ce5f4bd2a75ce9047f606bdd536e679"; // 10.0.1-stable, supports Godot 4.8
const app = fileURLToPath(new URL(".", import.meta.url));
const [platform, mode, ...extra] = process.argv.slice(2);
const arch = { linux: "x86_64", android: "arm64" }[platform];
const bundle = platform === "android" && mode === "--bundle";

const attempt = (cmd, ...args) => spawnSync(cmd, args, { cwd: app, stdio: "inherit", shell: process.platform === "win32" }).status;

function run(cmd, ...args) {
  if (attempt(cmd, ...args) !== 0) {
    console.error(`failed: ${cmd} ${args.join(" ")}`);
    process.exit(1);
  }
}

if (!arch || (mode !== undefined && !bundle) || extra.length) {
  console.error("usage: node app/build.mjs linux | android [--bundle]");
  process.exit(1);
}

// The app compares its results with those of the command-line core, built here from the same source.
const MAPS = ["junction", "town", "city"], MINUTES = 40, STEPS_A_MINUTE = 300;
for (const file of readdirSync(join(app, "../core/scenarios")).filter((f) => f.endsWith(".txt"))) copyFileSync(join(app, "../core/scenarios", file), join(app, "scenarios", file));
// For the hints: of the designs that win a level, the cheapest. Each file starts with "# $160k, 21%".
const solutions = join(app, "../core/scenarios/solutions"), hints = join(app, "scenarios/hints");
rmSync(hints, { recursive: true, force: true });
mkdirSync(hints, { recursive: true });
const cheapest = {};
for (const file of readdirSync(solutions)) {
  const text = readFileSync(join(solutions, file), "utf8"), level = file.replace(/-\d+\.txt$/, ""), cost = Number(/^# \$(\d+)k/.exec(text)?.[1]) + text.length / 1e6; // the shorter of two
  if (!(cost >= cheapest[level]?.cost)) cheapest[level] = { cost, text };
}
for (const [level, { text }] of Object.entries(cheapest)) writeFileSync(join(hints, `${level}.txt`), text);
run("node", "../core/check.mjs", "build");
const results = {};
for (const map of MAPS) {
  const r = spawnSync(join(app, "../build/core/traffic_run"), [join(app, `scenarios/${map}.txt`), String(MINUTES)], { encoding: "utf8" });
  results[map] = /^checksum (\w{16})$/m.exec(r.stdout)?.[1];
  if (r.status !== 0 || !results[map]) {
    console.error(`failed: traffic_run ${map}\n${r.stderr}`);
    process.exit(1);
  }
}
writeFileSync(join(app, "scenarios/expected.json"), JSON.stringify({ steps: MINUTES * STEPS_A_MINUTE, results }));

const bindings = join(app, "build", "godot-cpp");
// Without its own .git, the commands below would act on this repository instead.
if (!existsSync(join(bindings, ".git"))) run("git", "init", "-q", "build/godot-cpp");
if (attempt("git", "-C", "build/godot-cpp", "cat-file", "-e", GODOT_CPP) !== 0) {
  run("git", "-C", "build/godot-cpp", "fetch", "-q", "--depth", "1", "https://github.com/godotengine/godot-cpp", GODOT_CPP);
}
run("git", "-C", "build/godot-cpp", "checkout", "-q", GODOT_CPP);
run("scons", `-j${availableParallelism()}`, `platform=${platform}`, "target=template_release", `arch=${arch}`);
// SCons keeps the old date when nothing changed, but test.mjs compares dates.
utimesSync(join(app, "bin", `libtraffic.${platform}.template_release.${arch}.so`), new Date(), new Date());
// Godot 4.8 crashes on exit after the very first import of a project with an extension. The second one is clean.
const imported = ["godot", "--headless", "--path", ".", "--import"];
if (attempt(...imported) !== 0) run(...imported);
if (bundle) {
  const template = join(app, "android", "build");
  const installed = existsSync(join(template, "gradlew")) && existsSync(join(template, "gradle", "wrapper", "gradle-wrapper.jar"));
  const install = installed ? [] : ["--install-android-build-template"];
  run("godot", "--headless", "--path", ".", ...install, "--export-release", "Google Play", "build/city-traffic.aab");
} else if (platform === "android") {
  run("godot", "--headless", "--path", ".", "--export-release", "Android", "build/city-traffic.apk");
}
