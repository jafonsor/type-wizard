**Status:** done
**Blocked by:** 03

# Spacebar speed-up

Spec: `.scratch/polish-round/spec.md`, A6. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Hold Space: Enemies and stars faster, Charge frozen and gray, typing ignored, only on the live field.

## Acceptance criteria

- [x] Holding Space multiplies Enemy and star movement by `spaceSpeedFactor`; Stage clocks and spawn timing do not change.
- [x] The Charge does not drain, its Sticky Fill is frozen, the bar is gray in a rectangle; the Rhythm clock stops.
- [x] Letters typed while held are not a Keystroke or a Typo; releasing resumes the same Focus.
- [x] Space is inert in a Bomb Challenge, a Break, the Outpost, the Hangar and menus.
- [x] Stars streak short and green-tinted; a ring pulses round the Player; releasing returns all at once.
- [x] `spaceSpeedFactor` is a setting; README documents Space.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

38fd49b Spacebar Speed-up: hold Space for faster Enemies and stars, frozen gray Charge, typing ignored (spaceSpeedFactor)
