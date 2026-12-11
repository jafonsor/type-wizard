**Status:** ready-for-agent
**Blocked by:** 06

# Bomb Challenge Typo animation

Spec: `.scratch/polish-round/spec.md`, A7 (Typo animation). Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

The mistyped Word shakes and flashes red for 0.6 s, the range eases down, then the lowest blast.

## Acceptance criteria

- [ ] A Typo in a Bomb Challenge shakes and flashes the Word red for 0.6 s and shows the expected letter red with the wrong key briefly.
- [ ] The circle and bar ease to the lowest range, then the blast fires at the lowest range.
- [ ] Keys are ignored during the beat; the Streak, Rhythm and Bonus clear at the key.
- [ ] A Focused-Word Typo outside a Challenge is unchanged.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
