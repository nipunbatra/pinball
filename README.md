# Space Cadet — 3D Pinball

A from-scratch tribute to *3D Pinball for Windows — Space Cadet*, in a single HTML file.

**▶ Play: https://nipunbatra.github.io/pinball/**

No server, no build step, no assets, no libraries. One file, ~94 KB. Open `index.html` in
any modern browser and it runs — the physics, the artwork, the music and every sound effect
are all generated at runtime.

## Controls

| Key | Action |
| --- | --- |
| `Z` / `Left Shift` | Left flipper |
| `/` / `Right Shift` | Right flipper |
| `Space` | Hold to charge the plunger, release to launch |
| `←` `→` `↑` | Nudge the table — too much and you **TILT** |
| `P` | Pause |
| `F2` | New game |
| `S` / `M` | Sound / music |

Touch and mouse work too: tap the left or right half of the table to flip, and the
bottom-right corner for the plunger.

## The table

- **A-C-E lanes** — light all three for a **promotion**. Tapping a flipper button rotates
  which lanes are lit (*lane change*), so you can complete the set from whichever lane you
  can actually reach.
- **F-U-L drop targets** — clear the bank for 25,000 and **+1 bonus multiplier**.
- **Lock targets 1-2-3** — hit all three to light **LOCK**.
- **Wormhole** — scores big, or locks a ball when LOCK is lit. Three locks start
  **MULTIBALL**, where everything scores double.
- **Skill shot** — release the plunger inside the gold band on the power meter.
- **Rank ladder** — Cadet → Ensign → Lieutenant → Captain → Lt. Commander → Commander →
  Commodore → Admiral → **Fleet Admiral**. Every promotion permanently raises your
  scoring multiplier.
- **Missions** — a new objective each ball, worth a large bonus.

## How it works

**Physics.** A fixed-timestep solver at 8 substeps per frame with circle, capsule, line
segment and true arc colliders. Flippers are rotating capsules that impart surface velocity,
so where and when you catch the ball on the blade changes the shot. Friction is only charged
on real impacts — charging it on every resting contact (480×/sec) welds the ball to any
slope. A watchdog nudges anything that stops moving, and an auto-plunger clears the shooter
lane, so play can't stall.

**Audio.** Everything is Web Audio, synthesized live: a step sequencer running bass, arpeggio,
pad, lead and drums over a four-chord progression, plus around eighteen effects built from
oscillators and filtered noise. There are no audio files.

**Graphics.** Canvas 2D. The printed playfield artwork — nebula, ringed planet, orbit spokes,
navigation reticle, target plates — is rendered once to an offscreen canvas and blitted, so
the detail costs nothing per frame. Lamp inserts glow beneath the hardware, everything casts a
shadow, and chrome takes a specular offset up-left as if lit from above the cabinet.

## iOS app

There is a native SwiftUI port in [`ios/`](./ios) — the same table and physics
constants rebuilt in Swift, with seven **tours of duty**, saved high scores,
haptics, and shake-to-nudge. Physics, music and artwork are all generated at
runtime there too. See [`ios/README.md`](./ios/README.md) to build it.

It ships under its own name, **Nova Tilt**, with its own artwork. This page is a
personal tribute and says so; an App Store listing can't lean on someone else's
trademark, so the app carries none of it.

## Licence

MIT. Not affiliated with Microsoft or Maxis; made out of affection for the original.
