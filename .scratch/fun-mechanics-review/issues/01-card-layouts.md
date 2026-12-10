Type: grilling
Status: resolved
Blocked by: 

# Card layouts at the end

## Question

Which layout do the Trader Outpost and the Hangar keep? The owner said on 2026-12-03 that layout would be judged only at the end, with every upgrade. Look at the page (`tools/export-site.sh` or `ob-run`) at 1280x720, 900x500, 600x400 and 420x820.

- Trader Outpost: one row of nine 9-wide cards, a menu 82.6 units wide scaled to 0.75 at 16:9, small at narrow widths and touching both screen edges at 16:9. Keep, or a two-row Outpost?
- Hangar: four Upgrade cards in a row above the ship and a second row of three Comet cards below it, with `back`, Bolts and the hint moved to the title row.
- In a tall, narrow window the unscaled ship overlaps the card feet (Hangar, Outpost).
- During a Break the HUD's top-left Points, Bolts and Bomb places are left out (the Points sit under the ship, the Bomb card shows "Held n of 2"). Keep?
- The card text is the implementers' wording (e.g. "Blasts a circle", "+1 Life, filled").

Detail: Review notes of tickets 18, 19, 21, 25, 26 and 27 in `.scratch/fun-mechanics-build/issues/`; screenshots under their Comments and `*-browser/` folders (some were in a scratchpad that is gone: take fresh ones). If a layout changes, write it into spec section 16 and cut an implementation ticket.

## Answer

Decided with the owner, 2026-12-09:

- **Trader Outpost: the ring from the HUD prototype's layout D**, not a row (two rows rejected). The cards stand around the ship, two down each side and the rest in an arc over it (`ring()` in `fun-mechanics/prototypes/20-hud-screens/template.html`), so the player sees they are shooting at an option to pick it. **Picking a card fires a bullet animation**: when the word is completed, a shot flies from the ship to the card (same Shot as in play). The picked card then does its buy feedback.
- **Hangar: also the ring** (the prototype used it for both menus; the Upgrade cards form the arc and side cards, the three Comet cards join the same ring, `back` stays in the title row), with the same bullet animation on a card pick, a switch flip and `back`. The owner agreed to "yes to the others", read as: Hangar keeps its current content (four Upgrade cards + three Comet cards, `back`, Bolts, hint), laid out by the ring.
- **Tall, narrow windows:** the ship and cards must never overlap, at any aspect ratio. Overlap is a bug.
- **Break HUD:** keep the HUD's Points, Bolts and Bomb places out of Breaks. Bolts must still be visible on every Break screen that spends them.
- **Card wording:** accepted as written; re-read in "Play a full Round and check what was never seen".

Follow-up: spec section 16 (Menus) says the cards are around the ship; add the ring shape and the bullet animation, and cut an implementation ticket (`.scratch/fun-mechanics-build/issues/28-ring-menus-and-bullet-pick.md`).
