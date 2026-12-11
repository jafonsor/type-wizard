**Status:** done
**Blocked by:** 01, 05

# Focus circle and star hue

Spec: `.scratch/streak-charge-and-menus/spec.md`, A5, and its section E item 7. Brief: `../common-brief.md`.

## What to build

The one drawn range for the Focused Power Enemy or Comet, Focused/dimmed Words, line to the Player, star hue by Step; hidden until a Power with a range or a Comet kind is owned.

## Acceptance criteria

- [x] The circle appears at the first correct letter, not before.
- [x] Its radius follows the Sticky Fill's Step.
- [x] It fades on Typo and Tab, returns after Lock; Kill turns it into the ring burst.
- [x] None for Restore a Life (icon pulse and empty-Life glow instead).
- [x] Focused Word full brightness, others 70%.
- [x] Stars shift hue with the Step, no flicker.
- [x] None of it shows with no Power or Comet owned.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closing commit: af936a2. Tests in `common/test/FocusTests.hs`. After a Lock the circle does not return for a Power Enemy or Comet: the Typo that causes a Lock already took the Power or spoiled the Comet, so only a Tab then a fresh first letter brings it back (tested). Restore's icon pulse and Life glow are not gated by `rangeShown` (a Restore Enemy only exists once Restore is owned). The Kill of a Freeze or Push back Power Enemy now also fires the ring burst (round the Player, in the like Comet kind's colour). Screenshots: `.scratch/streak-charge-and-menus-build/07-focus-circle-and-stars/`.
