Type: grilling
Status: resolved
Blocked by:

# Assembling the spec

## Question

How do the map's decisions go together as the spec at `.scratch/fun-mechanics/spec.md`?

- Where decisions conflict or leave a gap, and which holds. Later tickets list what they replace.
- The order of implementation.
- Every rule and name the spec changes.

## Answer

Agreed with the owner, 2026-12-01.

The [spec](../spec.md) puts the map's decisions together. Every rule and name it changes is in its sections 1 and 2, and the order of implementation in section 19.

### Conflicts

- Killing the Stage 18 Boss wins at once, over "a Stage is over when the Boss and all other Enemies are dead".
- The 35-unit view of "Drawing the pixel art" replaces the field zoom of "HUD and Round screens".

### Gaps

Filled as listed under Comments, each agreed with the owner.

Glossary updated: Charge, Repeated Letter.

## Comments

- 2026-12-01. Known loose ends: the owner has not seen the last field zoom and card positions of the "HUD and Round screens" prototype; "Balancing numbers" did not check that the word list has enough Words of 9 to 14 letters; "Settings and saved progress" leaves setting ranges and descriptions to the spec or the build.
- 2026-12-01, agreed with the owner (all as recommended): Points and Bolts fractions carry over within a Round; menu words and cards are clickable; the order of implementation is groundwork, pixel field, Stages, Mini-bosses and Bosses, screens, Trader Outpost, Bolts and Hangar, Charge and Power Enemies, Bombs, Comets; the unseen cards and the 35-unit zoom are adopted and checked at steps 6 and 2; ranges and descriptions are written by the build and reviewed; every Stage's first Enemy spawns at once; 3 equal Waves with the pace rising across them and no spawns in breathers; Mini-bosses spread evenly, Extra Enemies at random; a list Word is chosen when it first shows, ignoring the start-letter limit if nothing fits; Break and winning screen after 1 s; exactly 2 Comets per Stage, kinds shuffled; an effect never doubles the Kill that fires it; in range means the centre; pushes slide over 0.3 s; typing an unbuyable item's word does nothing; `back` returns to the opening screen and Escape in the Trader Outpost abandons the Round; the Bolts counter follows the hex nuts, the ×2 timer covers Jackpot and the Streak Meter shows a share; the Caps Lock warning shows on menus.
- 2026-12-01. Word list checked with a trial 3 to 14 letter build (outside the repo): 5,310, 3,973, 2,552, 1,442, 731 and 313 Words of 9 to 14 letters.
- 2026-12-01. [Spec](../spec.md) drafted. Filled in while writing, waiting for the owner to confirm: the Sticky Fill slides at 0.6 Levels per second faster than the drain; Upgrade ranks add rather than compound; Escape is `back` in the Hangar and leaves to the start page from the winning screen and Round Summary; the `Words: N` line and "Esc: menu" hint go; the HUD, Menu included, is drawn on the canvas; with both reach Power Enemies alive the circles take the nearer one's colour; the stand-ins between implementation steps (section 19).
- 2026-12-01. The owner confirmed everything filled in while writing, and the spec with it.
