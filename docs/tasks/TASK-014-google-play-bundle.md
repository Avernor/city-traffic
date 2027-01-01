---
id: TASK-014
status: done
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
- [x] `node app/build.mjs android --bundle` produces a signed AAB. The existing Android APK command remains available.
- [x] The AAB declares `org.citytraffic.game`, API 36 and ARM64. Its bundle configuration and native library load segments support 16 KB pages.
- [x] The bundle includes the campaign maps, hints and native traffic extension.

## Verification
Run the Android bundle export, Bundletool validation, a signature check and native alignment checks. Run the repository verification suite. Track Play installation and the developer's signing and upload as release steps in the roadmap.

## Deliverables
The repeatable AAB command, a locally validated test-signed bundle and instructions for the owner's Play upload build.

## Results
Review: PASSED at `8cdea4a`. An independent review checked build mode selection, version metadata, signing inputs, and recovery from an incomplete template install.

Verification: PASSED for the local 0.13 bundle. Bundletool verified the bundle, with API 36, `PAGE_ALIGNMENT_16K`, and 59 maps and 59 hints. All three ARM64 libraries passed the ELF load-segment alignment checks. The final archive contains the revised campaign and carries the local QA signature.

**UNVERIFIED** Play installation and owner upload signing. These are tracked in the [Google Play release plan](../ROADMAP.md#google-play-release-plan).
