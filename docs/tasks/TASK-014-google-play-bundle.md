---
id: TASK-014
status: in-progress
owner: Codex
---
# TASK-014: Google Play bundle

## Objective
Build and validate the Android App Bundle that will go through Google Play testing.

## Context
City Traffic Test is distributed as a sideloaded APK. Google Play needs an Android App Bundle with the game's intended application ID and the developer's upload signing key.

## Scope
Add a Gradle AAB export to the existing Android build command and verify an ARM64 bundle locally. Document the signing inputs and the steps for testing it through Play.

## Non-goals
Play account setup, uploading to Play, live AdMob integration, and publishing.

## Constraints
Use `org.citytraffic.game`, target API 36 or newer, and check 16 KB native library support. Reference testing uses a local test signing key. The developer supplies the key used for the Play upload.

## Dependencies
Godot 4.8 export templates, Java, Android SDK and NDK, and an Android signing key. Play distribution also needs the developer's verified Console account.

## Files
`app/build.mjs`, `app/export_presets.cfg`, `app/project.godot`, `app/README.md` and the generated Android bundle.

## Tools and skills
Ponytail, Godot export, Android build tools and Bundletool.

## Acceptance criteria
- [ ] `node app/build.mjs android --bundle` produces a signed AAB. The existing Android APK command remains available.
- [ ] The AAB declares `org.citytraffic.game`, API 36 and ARM64. Its bundle configuration and native library load segments support 16 KB pages.
- [ ] The bundle includes the campaign maps, hints and native traffic extension.

## Verification
Run the Android bundle export, Bundletool validation, a signature check and native alignment checks. Run the repository verification suite. Track Play installation and the developer's signing and upload as release steps in the roadmap.

## Deliverables
The repeatable AAB command, a locally validated test-signed bundle and instructions for the owner's Play upload build.

## Results
Review pending. Verification pending.
