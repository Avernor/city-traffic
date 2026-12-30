// Builds the phone trials: node app/build.mjs linux | android
// Needs Godot 4.8 and SCons on PATH. Android also needs ANDROID_HOME, JAVA_HOME, Godot's export templates and a keystore (app/README.md).
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync } from "node:fs";
import { availableParallelism } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const GODOT_CPP = "7d69bf214ce5f4bd2a75ce9047f606bdd536e679"; // 10.0.1-stable, supports Godot 4.8
const app = fileURLToPath(new URL(".", import.meta.url));
const platform = process.argv[2];
const arch = { linux: "x86_64", android: "arm64" }[platform];

function run(cmd, ...args) {
  const r = spawnSync(cmd, args, { cwd: app, stdio: "inherit", shell: process.platform === "win32" });
  if (r.status !== 0) {
    console.error(`failed: ${cmd} ${args.join(" ")} ${r.error ?? ""}`);
    process.exit(1);
  }
}

if (!arch) {
  console.error("usage: node app/build.mjs linux | android");
  process.exit(1);
}
const bindings = join(app, "build", "godot-cpp");
if (!existsSync(bindings)) {
  mkdirSync(bindings, { recursive: true });
  run("git", "init", "-q", "build/godot-cpp");
}
run("git", "-C", "build/godot-cpp", "fetch", "-q", "--depth", "1", "https://github.com/godotengine/godot-cpp", GODOT_CPP);
run("git", "-C", "build/godot-cpp", "checkout", "-q", GODOT_CPP);
run("scons", `-j${availableParallelism()}`, `platform=${platform}`, "target=template_release", `arch=${arch}`);
run("godot", "--headless", "--path", ".", "--import");
if (platform === "android") run("godot", "--headless", "--path", ".", "--export-release", "Android", "build/traffic-trials.apk");
