# The app

Godot draws the traffic core and handles touch. Tasks: [TASK-005](../docs/tasks/TASK-005-traffic-on-screen.md), [TASK-006](../docs/tasks/TASK-006-road-editing.md), [TASK-007](../docs/tasks/TASK-007-first-playable-junction.md) to [TASK-010](../docs/tasks/TASK-010-whole-game-look.md).

| File | Holds |
| :- | :- |
| `native/binding.cpp` | `TrafficCore`: runs the core and hands over cars, stop lines and road shapes as flat arrays, and passes on changes to the roads. Smooths lane changes for drawing |
| `map_view.gd`, `road.gdshader`, `car.gdshader` | The map, and moving and zooming it |
| `levels.gd`, `progress.gd` | The levels in playing order, and what the player has reached |
| `tools.gd` | Touch a road or junction for its options, or draw with Build: each change with its price, undo and redo |
| `compare.gd` | After a win: the old town beside the new one in the same minutes of the rush hour |
| `rehearsal.gd` | The rush-hour test of some roads, run unseen on another thread |
| `scenery.gd`, `ground`, `haze`, `raised` and `tree.gdshader` | Meadows, houses, trees and the clouds at the edge of the map |
| `effects.gd`, `works.gdshader` | Short movements when roads change, floating prices, confetti |
| `life.gd`, `weather.gd`, `water.gdshader` | Boats, birds, a balloon, snow and leaves, water |
| `title.gd`, `clouds.gd`, `level_select.gd` | Title screen, the clouds between places, and the levels as stops along a road |
| `landmarks.gd` | The building each level is remembered by: cathedral, stadium, ski lift |
| `coach.gd` | The guide on the first level |
| `jam.gdshader` | The colours of slow roads |
| `feel.gd`, `sounds/` | Sound and vibration. `sounds/make.py` makes the sounds and `sounds/music.py` the music |
| `main.gd`, `ui.gd`, `dial.gd` | Buttons, the congestion dial, simulation clock, and showing the rush-hour test |
| `level.gd` | The cards of a level: goal, budgets and the result of the test |
| `phone_test.gd` | The test in the menu: same result as the PC, and the budgets of [ROADMAP.md](../docs/ROADMAP.md) |
| `scenarios/city.txt` | A map that holds more than 1,000 cars. The build copies the other maps from `core/scenarios`, and the cheapest design of each level to `scenarios/hints` |

- `node app/build.mjs linux`, then `node app/test.mjs`: build for this computer and run the headless tests.
- `node app/build.mjs android`: build `app/build/city-traffic.apk` for 64-bit ARM phones.

Both also run the command-line core on every map and store its checksums in the app, which compares its own results with them.

## Needed on the computer
- Godot 4.8 as `godot`, SCons, CMake and a C++17 compiler on `PATH`. The build fetches the pinned `godot-cpp` itself.
- For Android: the Godot 4.8 export templates, a Java 17 or later JDK, and an Android SDK with `cmdline-tools;latest`, `platform-tools`, `platforms;android-36`, `build-tools;36.1.0` and `ndk;28.1.13356709`. Set `ANDROID_HOME` and `JAVA_HOME` before starting Godot for the first time. After that, change the paths in its editor settings (Export > Android).
- A signing key, kept outside the repository: `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. An app signed with another key only installs after the old one is removed.
