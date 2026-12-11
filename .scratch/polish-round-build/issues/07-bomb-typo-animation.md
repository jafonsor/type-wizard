**Status:** done
**Blocked by:** 06

# Bomb Challenge Typo animation

Spec: `.scratch/polish-round/spec.md`, A7 (Typo animation). Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

The mistyped Word shakes and flashes red for 0.6 s, the range eases down, then the lowest blast.

## Acceptance criteria

- [x] A Typo in a Bomb Challenge shakes and flashes the Word red for 0.6 s and shows the expected letter red with the wrong key briefly.
- [x] The circle and bar ease to the lowest range, then the blast fires at the lowest range.
- [x] Keys are ignored during the beat; the Streak, Rhythm and Bonus clear at the key.
- [x] A Focused-Word Typo outside a Challenge is unchanged.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
- 32a2e9e Bomb Challenge Typo animation: 0.6 s shake and red flash, range eases to the lowest, then the blast; keys ignored during the beat
