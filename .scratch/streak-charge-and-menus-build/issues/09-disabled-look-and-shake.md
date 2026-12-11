**Status:** ready-for-agent
**Blocked by:** 08

# Disabled look and shake

Spec: `.scratch/streak-charge-and-menus/spec.md`, A9, and its section E item 9. Brief: `../common-brief.md`.

## What to build

Grey unaffordable Enemy with readable price, shake on typing an unaffordable or unavailable word, labels maxed/owned/full/held n/m, message line removed.

## Acceptance criteria

- [ ] Unaffordable items are muted (40%) with the price at normal brightness; the word stays typable.
- [ ] Typing an unaffordable or unavailable word shakes about 0.3 s, no message, Shot, Typo or sound, and resets.
- [ ] The labels maxed, owned, full, held 2/2 show in place of the price.
- [ ] Free switches are never muted.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
