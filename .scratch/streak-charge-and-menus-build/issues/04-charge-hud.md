**Status:** ready-for-agent
**Blocked by:** 01, 02

# Charge HUD

Spec: `.scratch/streak-charge-and-menus/spec.md`, A11 (and A2's Streak line), and its section E item 4. Brief: `../common-brief.md`.

## What to build

The scrolling lens, dimmed gap, 20-Step strip, Rhythm glow, flying +N, Bonus counter, Streak line; shown from the first Round. Check overlap (common-brief).

## Acceptance criteria

- [ ] The lens is centred on the Sticky Fill's top and never jolts across Steps 1 to 20 (shots).
- [ ] The gap between Sticky Fill and real fill is dimmed.
- [ ] The glow grows with the Rhythm; a full Rhythm flashes and the +N reaches the Bonus counter, which rises on arrival.
- [ ] Bar, glow, Bonus counter and Streak line show with no Power owned.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
