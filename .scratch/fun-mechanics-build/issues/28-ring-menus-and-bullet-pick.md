**Status:** done
**Blocked by:** none

# Ring menus and the bullet pick

From the review ticket "Card layouts at the end" (`.scratch/fun-mechanics-review/issues/01-card-layouts.md`).

## What to build

- Lay out the Trader Outpost and the Hangar cards as the ring of the HUD prototype's layout D: two cards down each side of the ship, the rest in an arc over it (`ring()` in `.scratch/fun-mechanics/prototypes/20-hud-screens/template.html`). The Hangar's Upgrade and Comet cards share the ring; `back`, Bolts and the hint stay in the title row.
- On completing a card's word (a buy, a Hangar switch, `back`, `next`), fire a Shot from the ship to that card, then run the existing feedback.
- The ship and the cards never overlap at any aspect ratio (check 1280x720, 900x500, 600x400, 420x820).
- Update spec section 16 (Menus) with the ring and the bullet pick.

## Acceptance criteria

- [x] Outpost and Hangar cards stand in the ring at the four sizes above, with no overlap with the ship or each other.
- [~] Completing a card's word shows a Shot flying from the ship to the card before the buy feedback. Shot ticked, "before" not: the Shot leaves as the word's effect happens, not ahead of it (see Comments).
- [x] Break HUD unchanged; Bolts visible on every Break screen that spends them.
- [x] Spec section 16 updated; tests and gates pass.


## Comments

Closing commit: Lay the Trader Outpost and Hangar cards in a ring and fire a Shot to a completed card (hash in `git log`).

- Ring: the Trader Outpost's four Upgrade cards two down each side (`hull`, `ward` left; `drag`, `loot` right), the other five in a flat arc over the ship; the Hangar's four Upgrade cards the sides and its three Comet cards the arc. The arc is flat, not curved as in the prototype: dipping the outer cards would run them into the side cards in 26 units of height. Checked in `common/test/RingTests.hs` at 1280x720, 900x500, 600x400 and 420x820 (no overlap with the ship, its Meter and Lives, the texts under it, the Charge bar and its label, the Streak line, the Stage line, or each other) and in a browser at the same four sizes (`.scratch/fun-mechanics-build/issues/28-screenshots/`).
- The Trader Outpost's ring is drawn at most 0.68 of full size at any width (its lower side cards must stay above the HUD's Charge bar and label), so its text is smaller than before at 16:9. The Hangar's is 0.88 at 16:9.
- The Shot is the Kill's Shot sprite, in the Streak's Shot colour, flying for `shotDuration` with the Kill's ease-out, drawn over every screen. The word's effect is NOT delayed until the Shot arrives: delaying it would put a pending action in every menu test and in the typing rules. So the Shot flies as the card changes (or as `next` and `back` open the next screen, over which it keeps flying). Owner question: is a delayed effect wanted?
- Untestable here: the look of the Shot in flight in a real session (seen once, over the Stage that `next` opens, in a dev build with the Shot duration lengthened).

Re-shot after the cap was lowered, on a staged Outpost (`?phase=outpost&points=400&bombs=1`, `tools/shoot-url.mjs --size`): `28-screenshots/outpost-restage-900x500.png` and `outpost-restage-600x400.png`. Looked at both: no card touches another, the lower side cards stay above the Charge bar, `next` and the Streak line do not meet. (The shots were staged by URL, not by playing as `ring.mjs` does.)
