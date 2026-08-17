# App Store listing — Nova Tilt

**Status: replied to App Review, awaiting response.**
App ID `6801517941`, submission `b08fd697-1a96-45c0-a0d0-99b03511f107`.

Rejected under Guideline 2.1 (Information Needed) — not content, not IP, just
the standard new-app dossier Apple sends most first submissions.

All seven requested items have been answered in the Resolution Center and
mirrored into the App Review notes, and a 75-second demo recorded on a physical
iPhone 16 (iOS 26.5.2) is attached to the version
(`NovaTilt-demo-iPhone16-iOS26.mp4`, 88 MB, asset state COMPLETE).

Apple's own guidance is that an information request needs a reply, not a
resubmission — and App Store Connect leaves "Resubmit to App Review" disabled,
which is consistent. The version will read REJECTED until Apple acts on the
reply.

**Build 1 is in TestFlight internal testing** and has been played on the
physical iPhone 16, which is what made the honest device answer possible. That
step should have come *before* the first submission; Apple's rejection notes
say as much ("Use TestFlight to distribute builds for beta testing on real
devices").

---

## Identity

| Field | Value |
| --- | --- |
| App Name (30 char max) | `Nova Tilt` |
| Subtitle (30 char max) | `Deep space pinball` |
| Bundle ID | `com.nipunbatra.novatilt` |
| SKU | `novatilt-001` |
| Primary category | Games → Action (Apple has no Arcade subcategory) |
| Secondary category | Games → Casual |
| Price | Free |
| Version | 1.0 |

## Promotional text (170 char max)

> Seven tours of duty, one steel ball. Real pinball physics, a synthesised
> soundtrack, and a table that fights harder the further out you fly.

## Description

> **Nova Tilt is a pinball table at the edge of explored space.**
>
> Flip, nudge and tilt your way through seven tours of duty — each with a
> score to beat, more gravity than the last, and less time to react at the
> flippers. Clear one and you're posted onward.
>
> **THE TABLE**
> • A-C-E lanes — light all three for a promotion. Tap a flipper to rotate
>   which lanes are lit and take the shot you can actually make.
> • F-U-L drop targets — clear the bank for a bonus multiplier.
> • Lock targets — hit all three to light the wormhole, then lock three balls
>   for MULTIBALL, where everything scores double.
> • Skill shot — release the plunger in the gold band on the power meter.
>
> **RISE THROUGH THE RANKS**
> Cadet, Ensign, Lieutenant, Captain, Commander, Commodore, Admiral — every
> promotion permanently multiplies your scoring for the rest of the game.
>
> **BUILT, NOT BOUGHT**
> The physics is a real solver: circle, capsule and arc colliders running eight
> substeps a frame, with flippers modelled as rotating capsules — so where and
> when you catch the ball on the blade genuinely changes the shot. Every sound
> and every note of music is synthesised live on your device. There isn't a
> single audio file or texture in the app.
>
> **NO STRINGS**
> No ads. No purchases. No account. No network connection. No data collected,
> ever. Your scores stay on your phone.

## Keywords (100 char max, comma separated)

```
pinball,arcade,flipper,retro,space,physics,offline,table,multiball,classic,no ads,tilt
```

*(94 characters.)*

## URLs

| Field | Value |
| --- | --- |
| Support URL | `https://github.com/nipunbatra/pinball` |
| Marketing URL | `https://nipunbatra.github.io/pinball/` |
| Privacy Policy URL | `https://nipunbatra.github.io/pinball/privacy.html` |

## App Privacy answers

**Data collection: No, we do not collect data from this app.** That single
answer completes the questionnaire — there are no follow-ups. It is accurate:
there is no networking code in the binary at all.

## Age rating

All categories **None**. Expected result: **4+**.

- No violence, sexual content, profanity, horror, gambling or drugs
- No user-generated content, no chat, no web browsing
- No unrestricted web access, no third-party ads

## Export compliance

`ITSAppUsesNonExemptEncryption` is already `false` in the Info.plist, so the
encryption questionnaire is skipped automatically. The app performs no
encryption.

## Screenshots

`store/screenshots/` — four 6.9-inch shots at 1320 × 2868, captured on iPhone
16 Pro Max:

| File | Shows |
| --- | --- |
| `01-menu.png` | Title, live table, high score |
| `02-play.png` | Table mid-play with score and mission |
| `03-tours.png` | The seven tours of duty |
| `04-scores.png` | Local high score table |

Apple accepts 6.9-inch shots as the only required iPhone size; they are scaled
down automatically for smaller devices. The app is **iPhone only**
(`TARGETED_DEVICE_FAMILY: "1"`), so no iPad screenshots are needed.

## Review notes

> Nova Tilt is a single-player pinball game. It is fully offline — no login,
> no network requests, no data collection — so no demo account is needed.
>
> Controls: touch the bottom-left or bottom-right of the screen for the
> flippers; touch and hold the bottom-right corner to charge the plunger and
> release to launch. Shaking the device nudges the table.
>
> All artwork, physics, sound and music are original work generated at runtime;
> the app bundles no third-party assets.

## Done

- [x] App record created (ID 6801517941)
- [x] Bundle ID `com.nipunbatra.novatilt` registered
- [x] App Store distribution profile created via API and installed
- [x] Release archive built, signed, exported and validated
- [x] Build 1 uploaded and attached to version 1.0
- [x] Description, keywords, promo text, subtitle, support/marketing URLs
- [x] Privacy policy URL, App Privacy published as "Data Not Collected"
- [x] Age rating declaration (expected 4+)
- [x] Content rights: no third-party content
- [x] Category: Games → Action / Casual
- [x] Price: free in all 175 territories
- [x] Four 6.9-inch screenshots uploaded
- [x] Copyright, release type (after approval)
- [x] App Review contact and notes, no demo account required
- [x] Submitted for review

## Still worth checking

**EU trader status.** App Store Connect shows a Digital Services Act banner
about providing trader status for EU distribution. It was not enforced at
submission, but it may gate the EU release. It is a declaration about who is
publishing, with address and contact details, so it has to be answered
personally under **Business**.

**Physical-device testing is now done.** Build 1 has been played on an
iPhone 16 (iOS 26.5.2) via TestFlight — a tour was cleared and the high score
passed 193,000, so flipper strength, drain difficulty and level progression all
hold up on real hardware. Haptics and shake-to-nudge remain unmeasured beyond
"they did not misbehave during that session".
