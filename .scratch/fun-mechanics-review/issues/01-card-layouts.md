Type: grilling
Status: open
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
