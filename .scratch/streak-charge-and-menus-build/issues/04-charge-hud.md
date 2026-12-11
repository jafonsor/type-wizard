**Status:** done
**Blocked by:** 01, 02

# Charge HUD

Spec: `.scratch/streak-charge-and-menus/spec.md`, A11 (and A2's Streak line), and its section E item 4. Brief: `../common-brief.md`.

## What to build

The scrolling lens, dimmed gap, 20-Step strip, Rhythm glow, flying +N, Bonus counter, Streak line; shown from the first Round. Check overlap (common-brief).

## Acceptance criteria

- [x] The lens is centred on the Sticky Fill's top and never jolts across Steps 1 to 20 (shots).
- [x] The gap between Sticky Fill and real fill is dimmed.
- [x] The glow grows with the Rhythm; a full Rhythm flashes and the +N reaches the Bonus counter, which rises on arrival.
- [x] Bar, glow, Bonus counter and Streak line show with no Power owned.
- [x] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

Closed in the commit "Charge HUD: scrolling lens, dimmed gap, 20-Step strip, Rhythm glow, flying +N, Bonus counter".
Shots: `04-charge-hud/lens-steps.png` (Steps 1 to 20), `04-charge-hud/narrow-bottoms.png` (1280x720, 900x500, 600x400, 420x820). The flying `+N` and the flash cannot be staged by URL (no payout parameter); they are pinned by `HudTests`.
