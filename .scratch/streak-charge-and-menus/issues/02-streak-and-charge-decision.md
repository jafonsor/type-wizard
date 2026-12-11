Type: grilling
Status: resolved
Blocked by: 01

# Streak and Charge decision

## Question

Using the prototype's result, lock how the Streak and Charge work: merged meter, crowding, or both. Cover the Bonus, what a Typo does, what the HUD shows, which glossary terms change, (no special crowding Enemy kind: decided in ticket 01, all Enemies slower and more of them).

## Answer

Decided with the owner, from the prototype of ticket 01.

**Rules**
- **Crowd:** no special Enemy kind. All Enemies are slower and there are more of them (amounts go to ticket 03).
- **Charge:** one bar per Round with many Charge Steps (about 20; exact count and numbers in ticket 03). Each correct letter fills it, it drains by step as today, and the Sticky Fill keeps today's rule (rises with the fill, holds 1 s, then slides down). The Charge Step is the one the Sticky Fill's top reaches. It sets the Power reach and the Bonus a full Rhythm pays.
- **Rhythm (new):** a hidden progress that fills while the Player keeps typing (a letter within 1.5 s; the prototype used 6 s per fill). It keeps its value when the Charge Step rises. It is cleared when the Charge Step falls. A full Rhythm pays Bonus +N, N growing with the Charge Step (the prototype: +1 to +5 over 20 steps), and restarts.
- **Bonus:** the +N added to each completed Word's points, the sum of the Rhythm payouts. A Step change never costs it. A Typo clears it and the Rhythm. It does **not** carry between Rounds (confirmed by the owner: it is earned by steady play within a Round, and keeping it would be strange).
- **Streak:** only data now: the count of Words completed without a Typo. It has no effect on Points. The Longest Streak is still tracked and shown in the Round Summary. Confirmed by the owner: the Streak starts at 0 each Round, so it matches the Longest Streak's definition, and nothing of it is carried or saved.
- **Distance Bonus:** dropped in ticket 03 (the double Points Power is bounded by the reach circle instead).
- **Typo:** clears the Streak, the Rhythm and the Bonus. It costs the Charge nothing beyond the letter not filling it, as today.

**HUD**
- The Charge is drawn as a scrolling lens centred on the Sticky Fill's top; the gap between it and the real fill is dimmed; a thin strip shows all steps.
- The Rhythm shows only as a glow on the current Charge Step, brighter the longer the Player stays; a full Rhythm flashes it and sends a `+N` flying from the step to the Bonus counter at the left of the Charge bar.
- The Streak Meter (ten squares above the Player) is removed. The Streak count stays as a small line.

**Glossary changes**
- **Charge Level** renamed **Charge Step** (same thing, many more of them); **Charge**: many steps, "rhythm" dropped from its _Avoid_ list; **Sticky Fill**: the lens is centred on its top and the gap to the real fill is dimmed.
- **Rhythm** added (above). _Avoid_: Streak bar.
- **Bonus** redefined (the Rhythm's payouts, cleared by a Typo, not carried). **Streak**: just data. **Longest Streak**: unchanged. **Streak Meter**: removed. **Points**: add the distance Bonus. **Typo**: clears the Rhythm and the Bonus too.
- Sections of the fun-mechanics spec this touches: 2 (rules that change), 3 (carried between Stages and Rounds), 7 (Points, Bolts and Streak), 11 (Charge), 12 and 13 (Charge Level in Powers and Comets), 14 (Bomb Challenge adds to the Streak), 16 (HUD), 17 (settings), 18 (saved progress: Streak and Bonus no longer saved).
