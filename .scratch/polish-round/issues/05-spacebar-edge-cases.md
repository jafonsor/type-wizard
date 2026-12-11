Type: grilling
Status: resolved
Blocked by: none

# Spacebar edge cases

## Question

Holding space freezes the Charge, speeds Enemies and stars 2x and ignores typing (ticket 01). Decide how it behaves in a Bomb Challenge, during a Break and when a Focus is already on an Enemy (drop it, or keep it); whether the 2x is a setting; and whether a hint tells the Player about it.

## Answer

Owner accepted all five recommendations:

- Bomb Challenge: space is inert (no freeze, no streaks, no gray bar; typing works as usual).
- Break, the second before it and the Outpost: space is inert; Outpost Words stay typeable. Space works only while the field is live.
- Focus: kept. Releasing space resumes the same partly typed Word; only Tab drops a Focus. The Focus circle stays drawn and the Enemy moves at the sped-up rate.
- Rhythm Bonus: its clock stops while space is held.
- The 2x becomes a setting (`spaceSpeedFactor`, default 2). No in-game key hint exists for Tab today (only README and glossary mention it), so no hint is added; the amendment notes that and may document space in the README only.
