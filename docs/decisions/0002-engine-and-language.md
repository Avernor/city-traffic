# 0002: Godot 4.8 app with a C++ traffic core

- Status: approved by the Product Owner on 2026-12-30
- Date: 2026-12-30

## Context
Android first, iOS possible later, 2D, about 1,000 simulated vehicles, headless automated tests. The rush-hour test in [0004](0004-congestion-and-victory.md) runs up to 12,000 steps at once.

Measured on one x86 server with the same car-following kernel (identical results): GDScript in Godot 4.8 took 0.36 ms per step for 1,000 vehicles, C++ took 0.005 ms, about 70 times less. No phone has been measured.

## Alternatives
- **All GDScript:** simplest build. Probably enough for live play, too slow for a quick rush-hour test (estimate: 0.36 ms kernel × 4 for the full simulation × 12,000 steps is about 17 s on the server, and a phone is assumed to be about 3 times slower) and for automated balance searches.
- **C# in Godot:** the Godot 4.8 documentation calls Android and iOS support experimental.
- **Rust core:** safer memory, but its Godot binding has a shorter mobile record.
- **Unity 6:** mature on mobile. Kept as the fallback; the C++ core would carry over.
- **Defold, Flutter, native Kotlin, Bevy:** smaller ecosystem, no game engine, or frequent breaking upgrades.

## Decision
Godot 4.8 with the Compatibility renderer and GDScript for the app. The traffic core is a C++ library without any Godot dependency, joined by a thin GDExtension.

## Consequences
- The core is tested and benchmarked without Godot, and survives a change of engine.
- The build needs the Android NDK (r28 or later aligns to the 16 KB pages Google Play requires), and iOS builds need a Mac.
- Reconsider if milestone 1 shows a blocking Android problem. Godot 4.7 is the first fallback.
- Measured later on the reference phone ([TASK-003](../tasks/TASK-003-phone-trials.md)): GDScript ran about as fast as on the server, not 3 times slower, so 12,000 steps in GDScript would take about 19 s. That still misses the 5 s budget, and C++ was about 45 times faster.
