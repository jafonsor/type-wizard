# 26: Shockwave Comet

**What to build:** The first Comet kind end to end: unlocked in the Hangar, bought in the Trader Outpost, and flying in with a Word of symbols whose Kill pushes the Enemies around it away.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 5, 9, 10, 13, 15)

**Blocked by:** 14 (Capitals), 21 (Hangar), 25 (Bombs)

**Status:** ready-for-agent

- [ ] `shockwave` unlocks for 40 Bolts, then costs 30 Points once per Round, then sells up to 3 ranks at 20 plus 10; a locked kind's card says why it cannot be bought
- [ ] From the next Stage, 2 Comets per Stage take the place of ordinary spawns; never a Power or Bolt Enemy
- [ ] A Comet carries 3 to 5 of the symbols of spec section 5, which the key shim reports and the start-letter rules treat as letters; symbols count for Streak, words per minute, Accuracy and Charge
- [ ] It flies at twice the Stage's Enemy speed (slower-movement ranks apply); touching the Player removes it, costing a Life outside the Grace Period
- [ ] Its Kill pays, then pushes every Enemy in reach 4 units (plus 2 per rank) away from the Player; reach is set by the Charge Level and shown only by a burst; a Typo removes effect and icon
- [ ] A bombed Comet gives Points and no effect
- [ ] The violet head, trail, icon and burst follow spec section 15
- [ ] The Comet numbers and prices are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
