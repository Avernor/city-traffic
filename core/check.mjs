// The checks for core/, called by scripts/verify.mjs: node core/check.mjs NAME
// Exit code 77 means the check could not run here. In CI that is a failure.
import { spawn, spawnSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const core = dirname(fileURLToPath(import.meta.url));
const build = join(dirname(core), "build", "core");
const windows = process.platform === "win32";
const CLANG_VERSION = 18; // Other versions format and warn differently.
// The roadmap allows 0.4 ms on the reference phone, which took about twice as long as a server in TASK-003.
const STEP_LIMIT_MS = 0.4 / 2;

const STANDARD_HEADERS = new Set(
  "algorithm chrono cmath cstdint cstdio cstdlib cstring deque fstream functional limits locale map numeric optional queue set sstream string string_view tuple utility vector".split(" "),
);
// Results of these differ between systems, or between runs.
const NOT_REPEATABLE =
  /\b(sin|cos|tan|asin|acos|atan|atan2|exp|exp2|log|log2|log10|pow|cbrt|hypot|fma|rand|srand|random_device|mt19937|\w+_distribution|chrono|time_t|clock|unordered_\w+|float|thread|async)\b/;

export function architectureProblems(file, text) {
  const problems = [];
  const code = text.replace(/\/\*[\s\S]*?\*\//g, "").replace(/\/\/.*$/gm, "");
  if (/godot/i.test(text)) problems.push(`${file}: mentions Godot`);
  for (const [, , name] of code.matchAll(/^[ \t]*#[ \t]*include[ \t]*([<"])([^>"]+)[>"]/gm)) {
    const own = name.endsWith(".hpp") && existsSync(join(core, dirname(file), name));
    if (!own && !STANDARD_HEADERS.has(name) && !existsSync(join(core, "src", name))) problems.push(`${file}: includes ${name}, which is not part of the core or on the list of standard headers`);
  }
  if (/\b(find_package|FetchContent|ExternalProject|ffast-math|fp:fast)/.test(text)) problems.push(`${file}: pulls in a library or loosens the maths`);
  if (/^src[\\/]/.test(file)) {
    const found = code.replace(/^[ \t]*#.*$/gm, "").match(NOT_REPEATABLE);
    if (found) problems.push(`${file}: ${found[0]} is not repeatable on every device`);
  }
  return problems;
}

const files = (pattern) =>
  readdirSync(core, { recursive: true, withFileTypes: true })
    .filter((e) => e.isFile() && pattern.test(e.name))
    .map((e) => relative(core, join(e.parentPath, e.name)));

function unavailable(why, allowedInCi = false) {
  console.log(why);
  process.exit(process.env.CI && !allowedInCi ? 1 : 77);
}

function needClang(tool) {
  const version = spawnSync(tool, ["--version"], { encoding: "utf8" }).stdout?.match(/version (\d+)/)?.[1];
  // One system is enough for style, and Windows machines carry another version.
  if (Number(version) !== CLANG_VERSION) unavailable(`${tool} ${CLANG_VERSION} is needed, found ${version ?? "none"}`, windows);
}

function run(command, args) {
  const r = spawnSync(command, args, { cwd: core, stdio: "inherit" });
  if (r.status !== 0) {
    if (r.error) console.log(String(r.error));
    process.exit(1);
  }
}

function program(name) {
  if (spawnSync("cmake", ["--version"]).status !== 0) unavailable("CMake is not installed");
  if (!existsSync(join(build, "CMakeCache.txt"))) {
    const r = spawnSync("cmake", ["-S", core, "-B", build], { encoding: "utf8" });
    if (r.status !== 0) {
      console.log(r.stdout + r.stderr);
      if (/No CMAKE_CXX_COMPILER could be found/.test(r.stderr)) unavailable("no C++ compiler was found");
      process.exit(1);
    }
  }
  run("cmake", ["--build", build, "--config", "Release", "--parallel"]);
  const file = name + (windows ? ".exe" : "");
  return [join(build, "Release", file), join(build, file)].find(existsSync);
}

const checks = {
  format() {
    needClang("clang-format");
    run("clang-format", ["--dry-run", "-Werror", ...files(/\.[ch]pp$/)]);
  },
  async lint() {
    needClang("clang-tidy");
    const results = await Promise.all(
      files(/\.cpp$/).map(
        (file) =>
          new Promise((done) => {
            const p = spawn("clang-tidy", ["--quiet", file, "--", "-std=c++17", "-Isrc"], { cwd: core });
            let output = "";
            p.stdout.on("data", (d) => (output += d));
            p.on("close", (code) => done(code === 0 ? "" : output || `${file}: clang-tidy failed`));
          }),
      ),
    );
    const problems = results.filter(Boolean);
    if (problems.length) console.log(problems.join("\n"));
    process.exit(problems.length ? 1 : 0);
  },
  architecture() {
    const problems = files(/\.([ch]pp|cc|cxx|c|h|hh|inl|cmake)$|^CMakeLists\.txt$/).flatMap((f) => architectureProblems(f, readFileSync(join(core, f), "utf8")));
    if (problems.length) console.log(problems.join("\n"));
    process.exit(problems.length ? 1 : 0);
  },
  build: () => program("traffic_run"),
  unit() {
    run(process.execPath, ["--test", "--test-reporter=dot", "tests/check.test.mjs"]);
    run(program("traffic_tests"), ["unit"]);
  },
  integration: () => run(program("traffic_tests"), ["integration", "scenarios"]),
  // Every scenario with budgets is a level: it can still be won with its stored designs, and is lost without them.
  async levels() {
    const folder = join(core, "scenarios");
    const levels = readdirSync(folder).filter((f) => f.endsWith(".txt") && /^budget /m.test(readFileSync(join(folder, f), "utf8")));
    const search = program("traffic_search");
    const waiting = levels.map((f) => join(folder, f));
    let bad = 0;
    const work = async () => {
      while (waiting.length) {
        // Not `bad += await`, which would add to the number from before the wait.
        const code = await new Promise((done) => spawn(search, ["check", waiting.pop()], { stdio: "inherit" }).on("close", done));
        if (code !== 0) bad++; // null: stopped by a signal
      }
    };
    await Promise.all(Array.from({ length: availableParallelism() }, work));
    for (const [trick, reason] of [["nowhere", "leads nowhere"], ["unused", "hardly anyone uses"]]) {
      const r = spawnSync(search, ["check", join(core, "tests", "tricks", `${trick}.txt`)], { encoding: "utf8" });
      if (r.status === 1 && r.stdout.includes(reason)) continue;
      console.log(`the check does not notice the trick in tests/tricks/${trick}.txt`);
      bad++;
    }
    console.log(`${levels.length} levels, ${bad} with a problem`);
    process.exit(bad ? 1 : 0);
  },
  performance: () => run(program("traffic_bench"), ["speed", String(STEP_LIMIT_MS)]),
};

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const check = checks[process.argv[2]];
  if (!check) {
    console.log(`usage: node core/check.mjs ${Object.keys(checks).join("|")}`);
    process.exit(2);
  }
  await check();
}
