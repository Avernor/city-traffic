# Phone trials

Throwaway test app for [TASK-003](../docs/tasks/TASK-003-phone-trials.md). Only the build setup is meant to stay.

- `node app/build.mjs linux`, then `node app/test.mjs`: build for this computer and run the headless tests.
- `node app/build.mjs android`: build `app/build/traffic-trials.apk` for 64-bit ARM phones.

## Needed on the computer
- Godot 4.8 as `godot` and SCons on `PATH`. The build fetches the pinned `godot-cpp` itself.
- For Android: the Godot 4.8 export templates, a Java 17 or later JDK, and an Android SDK with `platform-tools`, `platforms;android-36`, `build-tools;36.1.0` and `ndk;28.1.13356709`. Set `ANDROID_HOME` and `JAVA_HOME` before starting Godot for the first time. After that, change the paths in its editor settings (Export > Android).
- A signing key, kept outside the repository: `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. An app signed with another key only installs after the old one is removed.
