Type: grilling
Status: resolved
Blocked by: 

# Bomb rules the spec left open

## Question

Four rules of Bombs (spec sections 14 and 16) were the implementers' choice. Decide each; change the spec where the answer differs.

1. Challenge speed counts correct letters after the first, over 5, per minute of the Challenge's own clock, and reads 0 until two letters are typed (`Bomb.hs` `challengeSpeed`). Should the first letter count? Should it use the Words' real length?
2. Enter with no Enemy on the field does nothing and keeps the Bomb. Wanted?
3. A Typo blast with nothing in range still spends the Bomb. Wanted?
4. Symbols typed in a Bomb Challenge do nothing (only letters reach `bombKey`). Wanted, given Comet Words use symbols?

Detail: ticket 25 Review note; `BombTests`.

## Answer

1. Speed convention kept (first letter not counted, fixed 5 letters per word, 0 until two letters); written into spec section 14. The owner's concern was the range circle flashing as the speed changes: it now uses the Sticky Fill's lag on the way down (instant up, hold, then slide), is drawn like the reach circles, and the blast uses the radius shown at the last key (my reading of "what you see is what you get"; the owner did not object).
2. Enter with no Enemy does nothing and keeps the Bomb: wanted.
3. A Bomb is spent whatever it hits, a Typo blast with nothing in range included: wanted.
4. A symbol in a Challenge is a Typo (as the glossary says); the code ignored it. Modifier keys alone stay ignored.

Spec section 14 updated. Code change: `.scratch/fun-mechanics-build/issues/29-bomb-range-and-symbol-typo.md`.
