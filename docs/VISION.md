# Vision

## Confirmed by the Product Owner (brief of 2026-12-30)
- An original mobile puzzle game about traffic engineering, not city building.
- The player gets a congested road network and a limited budget, and redesigns the roads until congestion stays below a target.
- Several different solutions must work in every scenario. Nothing is scripted around one answer.
- Android first. An iOS release stays possible.
- Easy, Normal and Hard change only the budget. Demand, network and target stay the same.
- Congestion comes from simulated vehicles, never from scripted animation.
- Godot 4.8 with a C++ traffic core: [decision 0002](decisions/0002-engine-and-language.md).
- The first milestone is a small playable prototype that proves the core loop is fun: one congested junction and four tools (build a road, demolish, one or two lanes per direction, signal or give way).
- Wins are judged by a repeatable rush-hour test, and the budget limits the finished design: [decision 0004](decisions/0004-congestion-and-victory.md).

## Preferred by the Product Owner, open to a better argument
- Top-down 2D with a clean, readable style.

## Core principles
- Reward creativity, observation and efficient engineering.
- Show why traffic is jammed; never tell the player what to build.
- Approachable without traffic-engineering knowledge.
- No grinding, artificial difficulty or monetisation that harms play.

## Not in the prototype
Scenario editor, challenges, replays, medals, sandbox, trucks, curved roads, bridges, tunnels, roundabout tool and custom signal timing. The order in which they may arrive is in [ROADMAP.md](ROADMAP.md).

## Open questions (Product Owner decides)
1. Landscape or portrait? Landscape is recommended.
2. Which Android phone is the reference device?
3. Business model.
