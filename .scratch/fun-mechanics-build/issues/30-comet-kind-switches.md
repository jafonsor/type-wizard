**Status:** done
**Blocked by:** none

# Hangar switches for the Comet kinds

From the review ticket "Comet rules the spec left open" (`.scratch/fun-mechanics-review/issues/03-comets.md`). Spec section 13 has the rule.

## What to build

- Each Comet kind unlocked in the Hangar (Shockwave, Freeze, Jackpot) gets an on/off switch on its Hangar card, like the switches on owned Upgrades (spec section 10), persisted with the Hangar's other switches.
- A kind switched off is not sold in the Trader Outpost and is not drawn when a Stage's 2 Comets are chosen; with none on, a Stage has no Comets. A rank already bought in the Round stays until the Round ends.
- Typing the switch's word (as for `Hull`, `Ward`, `Drag`, `Loot`) toggles it; pick the words in the glossary's style and add them to the spec's Hangar table.

## Acceptance criteria

- [x] A pure test: with a kind off, the Outpost offer and the Stage's Comet draw leave it out.
- [x] A pure test: with all kinds off, a Stage spawns no Comets.
- [x] The switch state survives a reload.

## Comments

Closing commit: 10fadc9 Add Hangar switches for the Comet kinds: off means not sold in the Trader Outpost and not drawn for a Stage
