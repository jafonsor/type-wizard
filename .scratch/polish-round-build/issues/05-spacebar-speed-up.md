**Status:** ready-for-agent
**Blocked by:** 03

# Spacebar speed-up

Spec: `.scratch/polish-round/spec.md`, A6. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Hold Space: Enemies and stars faster, Charge frozen and gray, typing ignored, only on the live field.

## Acceptance criteria

- [ ] Holding Space multiplies Enemy and star movement by `spaceSpeedFactor`; Stage clocks and spawn timing do not change.
- [ ] The Charge does not drain, its Sticky Fill is frozen, the bar is gray in a rectangle; the Rhythm clock stops.
- [ ] Letters typed while held are not a Keystroke or a Typo; releasing resumes the same Focus.
- [ ] Space is inert in a Bomb Challenge, a Break, the Outpost, the Hangar and menus.
- [ ] Stars streak short and green-tinted; a ring pulses round the Player; releasing returns all at once.
- [ ] `spaceSpeedFactor` is a setting; README documents Space.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
