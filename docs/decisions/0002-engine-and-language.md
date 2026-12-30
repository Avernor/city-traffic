# 0002: Godot 4.8 app with a C++ traffic core

- Status: proposed
- Date: 2026-12-30

## Context
Android first, iOS possible later, 2D, about 1,000 simulated vehicles, headless automated tests. The rush-hour test in [0004](0004-congestion-and-victory.md) runs 7,500 steps at once.

Measured on one x86 server with the same car-following kernel (identical results): GDScript in Godot 4.8 took 0.36 ms per step for 1,000 vehicles, C++ took 0.005 ms, about 70 times less. No phone has been measured.

## Alternatives
- **All GDScript:** simplest build. Probably enough for live play, too slow for a quick rush-hour test (estimated 30 s or more on a phone) and for automated balance searches.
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
