**Status:** ready-for-agent
**Blocked by:** none

# Ring menus and the bullet pick

From the review ticket "Card layouts at the end" (`.scratch/fun-mechanics-review/issues/01-card-layouts.md`).

## What to build

- Lay out the Trader Outpost and the Hangar cards as the ring of the HUD prototype's layout D: two cards down each side of the ship, the rest in an arc over it (`ring()` in `.scratch/fun-mechanics/prototypes/20-hud-screens/template.html`). The Hangar's Upgrade and Comet cards share the ring; `back`, Bolts and the hint stay in the title row.
- On completing a card's word (a buy, a Hangar switch, `back`, `next`), fire a Shot from the ship to that card, then run the existing feedback.
- The ship and the cards never overlap at any aspect ratio (check 1280x720, 900x500, 600x400, 420x820).
- Update spec section 16 (Menus) with the ring and the bullet pick.

## Acceptance criteria

- [ ] Outpost and Hangar cards stand in the ring at the four sizes above, with no overlap with the ship or each other.
- [ ] Completing a card's word shows a Shot flying from the ship to the card before the buy feedback.
- [ ] Break HUD unchanged; Bolts visible on every Break screen that spends them.
- [ ] Spec section 16 updated; tests and gates pass.
