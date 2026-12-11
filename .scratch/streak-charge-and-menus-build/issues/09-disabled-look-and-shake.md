**Status:** done
**Blocked by:** 08

# Disabled look and shake

Spec: `.scratch/streak-charge-and-menus/spec.md`, A9, and its section E item 9. Brief: `../common-brief.md`.

## What to build

Grey unaffordable Enemy with readable price, shake on typing an unaffordable or unavailable word, labels maxed/owned/full/held n/m, message line removed.

## Acceptance criteria

- [x] Unaffordable items are muted (40%) with the price at normal brightness; the word stays typable.
- [x] Typing an unaffordable or unavailable word shakes about 0.3 s, no message, Shot, Typo or sound, and resets.
- [x] The labels maxed, owned, full, held 2/2 show in place of the price.
- [x] Free switches are never muted.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
- Closing commit: 096cfdc. `owned` is in `labelText` and used for a Hangar unlock Enemy of something already owned, but that Enemy shows its switch instead, so the label has no screen yet (ticket 10's extra Power Enemies bring it). The Outpost's Comet cards for a kind not unlocked keep "Unlock in Hangar" / "Off in Hangar" (dimmed, typable, shake).
