# Space Cadet — iOS

A native SwiftUI port of the [web game](../index.html). Same table, same
physics constants, rebuilt in Swift with tours of duty, saved scores and
haptics.

The Xcode project is generated from [`project.yml`](./project.yml) via
[XcodeGen](https://github.com/yonaskolb/XcodeGen) — the `.xcodeproj` is not
checked in.

## Build

```sh
brew install xcodegen
```

```sh
cd ios && xcodegen generate && open SpaceCadet.xcodeproj
```

Set a development team under **Signing & Capabilities** to run on a device.
Minimum deployment target is iOS 17.0. Portrait only.

The bundle ID is shared with `detectsegment`, the same trick `iphone-respiration`
uses to stay under the free-tier 3-app-ID limit. Change
`PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` if you want it installed alongside
those apps rather than replacing them.

## Controls

| Gesture | Action |
| --- | --- |
| Touch bottom-left / bottom-right | Left / right flipper |
| Hold the bottom-right corner, release | Plunger — hold longer for more power |
| Shake the phone | Nudge the table (three shoves and you **TILT**) |

Tapping a flipper button also performs a **lane change**, rotating which A-C-E
lanes are lit. The centre lane is a near-vertical shot; without lane change,
promotions would be vanishingly rare.

## Tours of duty

Seven tours. Each has a target score to reach before you run out of balls;
clear it and you're posted onward with a fresh set of balls and a table that
fights harder — more gravity, less ball save. Progress unlocks permanently, so
you can restart from any tour you've reached.

| # | Tour | Target | Gravity | Ball save |
| --- | --- | --- | --- | --- |
| 1 | Basic Training | 150,000 | 880 | 12 s |
| 2 | First Posting | 300,000 | 950 | 9 s |
| 3 | Deep Patrol | 550,000 | 1000 | 7 s |
| 4 | Contact | 900,000 | 1060 | 5 s |
| 5 | Running Battle | 1,400,000 | 1120 | 4 s |
| 6 | The Long Dark | 2,000,000 | 1180 | 3 s (4 balls) |
| 7 | Fleet Command | 3,000,000 | 1240 | 3 s (4 balls) |

Rank (Cadet → Fleet Admiral) is separate: it advances by completing the A-C-E
lanes and permanently multiplies scoring within a game.

## Architecture

| File | Role |
| --- | --- |
| `Playfield.swift` | Table geometry — every wall, arc, target and pivot |
| `Physics.swift` | `Vec2`, ball/flipper bodies, collision primitives |
| `GameEngine.swift` | `@Observable` game state and flow |
| `GameEngine+Update.swift` | Fixed-timestep physics step and feature logic |
| `Levels.swift` | Tour definitions, rank ladder, score formatting |
| `ScoreStore.swift` | JSON persistence in Application Support |
| `PlayfieldArt.swift` | Static printed artwork, rendered once to a bitmap |
| `PlayfieldView.swift` | Live `Canvas` rendering |
| `GameScreen.swift` | Table plus controls, status bar, modals |
| `Screens.swift` | Menu, tour select, high scores |
| `AudioEngine.swift` | Real-time synthesis — SFX and music, no audio assets |
| `Haptics.swift` | Impact feedback, rate-limited |

**Physics** runs at 8 substeps a frame off a `CADisplayLink`, with circle,
capsule, segment and true-arc colliders. Flippers are rotating capsules that
impart surface velocity, so where and when you catch the ball on the blade
changes the shot.

Two constants carry hard-won meaning and shouldn't be casually tuned:

- Friction is charged **only on real impacts**. Charging it on every resting
  contact costs the ball its tangential velocity 480× a second and welds it to
  any slope.
- The lower guides must end **past** the flipper pivot, over the blade. Ending
  short leaves a V between guide and hub that swallows the ball.

**Audio** is an `AVAudioSourceNode` render callback mixing a pool of voices,
plus a step sequencer for the music. There are no audio files.

**Graphics** are SwiftUI `Canvas`. The printed playfield — nebula, ringed
planet, orbit spokes, navigation reticle — is rendered once into a bitmap and
blitted, so the detail costs nothing per frame.

## Known gaps

Tuned by numbers and verified in the simulator, not by extended play on a
device. Flipper strength, drain difficulty and the tilt threshold are all
single constants in `Playfield.swift` / `GameEngine.swift` if they feel wrong.
There is no app icon yet — `Assets.xcassets/AppIcon.appiconset` expects an
`Icon-1024.png`.
