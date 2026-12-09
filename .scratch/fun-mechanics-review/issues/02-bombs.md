Type: grilling
Status: open
Blocked by: 

# Bomb rules the spec left open

## Question

Four rules of Bombs (spec sections 14 and 16) were the implementers' choice. Decide each; change the spec where the answer differs.

1. Challenge speed counts correct letters after the first, over 5, per minute of the Challenge's own clock, and reads 0 until two letters are typed (`Bomb.hs` `challengeSpeed`). Should the first letter count? Should it use the Words' real length?
2. Enter with no Enemy on the field does nothing and keeps the Bomb. Wanted?
3. A Typo blast with nothing in range still spends the Bomb. Wanted?
4. Symbols typed in a Bomb Challenge do nothing (only letters reach `bombKey`). Wanted, given Comet Words use symbols?

Detail: ticket 25 Review note; `BombTests`.
