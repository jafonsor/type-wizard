**Status:** done
**Blocked by:** 01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11

# Settings, README and glossary

Spec: `.scratch/streak-charge-and-menus/spec.md`, B and C, and its section E item 12. Brief: `../common-brief.md`.

## What to build

Whatever of B and C earlier tickets did not do: new settings with ranges and one-sentence descriptions (ADR 0005), removed settings, glossary edits, README text, tests of removed rules replaced.

## Acceptance criteria

- [x] Every new setting in B has a range and description; removed ones are gone.
- [x] GLOSSARY.md has the edits of section C.
- [x] README matches the rules; no test pins a removed rule.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closing commit: 8142a0c

New settings (each with range and description): `restoreUnlockPrice`, `freezeUnlockPrice`, `pushUnlockPrice`, `doubleUnlockPrice` (Prices, Bolts 0 to 1000000; the Hangar Power prices were constants in `Game.Hangar`); Animation group: `explodeReturnTime` (0 to 60 s), `floatPixels` (0 to 100), `shakeTime` (0 to 60 s), `rangeFade` (0.01 to 60 s), `starHueEase` (0.1 to 60 s; the hue's time constant is 0.325 of it, which keeps today's 0.65 s at 2 s), `otherWordsPercent` and `unaffordablePercent` (0 to 100). Each was a constant (`Game.Menu`, `Game.Reach`, `Game.Scene.Menu`), so `powerPrice`, `unlockPower*`, `blastEnd`, `shakeEnd`, `shakeOffset`, `floatOffset`, `reachAdvance`, `otherWordsAlpha` and `toneColour` now take the settings. Already done by earlier tickets: Charge, Rhythm, Bonus, reach and double-Points ends, extra Power Enemy prices, Crowd multipliers (in the Stage table), no removed setting left.

Deviations: `streakGroupSize` stays (it places the Shot and Plus Signs on the colour ramp, a visual the amendment did not remove), though section B lists it as removed. Fixed, not settings: `reachFadeIn` (0.15 s), `reachResize`, the shake's reach and waves, the float's period. README: the "Reach circles" paragraph (four quarters, Levels) rewritten as the Focus circle; the Hangar, the ring and the settings-change table updated; the Cursor section's setting count corrected. GLOSSARY: Power, Hangar, Sticky Fill, Points edited and Focus circle added (the rest of section C was done by earlier tickets). Red then green: the new setting tests failed (setting changed, behaviour not) before the constants were replaced; see the commit's tests in `DefaultsTests`, `LiveSettingsTests`, `PowerUnlockTests`, `LookTests`, `DisabledTests`, `FocusTests`.
