**Status:** ready-for-agent
**Blocked by:** 01, 05

# Focus circle and star hue

Spec: `.scratch/streak-charge-and-menus/spec.md`, A5, and its section E item 7. Brief: `../common-brief.md`.

## What to build

The one drawn range for the Focused Power Enemy or Comet, Focused/dimmed Words, line to the Player, star hue by Step; hidden until a Power with a range or a Comet kind is owned.

## Acceptance criteria

- [ ] The circle appears at the first correct letter, not before.
- [ ] Its radius follows the Sticky Fill's Step.
- [ ] It fades on Typo and Tab, returns after Lock; Kill turns it into the ring burst.
- [ ] None for Restore a Life (icon pulse and empty-Life glow instead).
- [ ] Focused Word full brightness, others 70%.
- [ ] Stars shift hue with the Step, no flicker.
- [ ] None of it shows with no Power or Comet owned.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
