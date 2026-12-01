# 15: Bosses and Breaks

**What to build:** Each Stage ends with a Boss. Clearing it opens a Break, ended by Enter until ticket 16, and killing the Stage 18 Boss wins the Round.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 4, 6, 15)

**Blocked by:** 12 (HUD layout and Stage progress), 13 (Mini-bosses)

**Status:** ready-for-agent

- [ ] The Stage table gains the Boss Words column; once the Wave time is over, the next spawn due is the Boss, and nothing spawns after it
- [ ] A Boss behaves as a Mini-boss does (its Words included), with its own hexagon hull, ring and pulsing core, and a 2.4 unit Hit distance
- [ ] In Stages 1 to 17 a Break, an empty field ended by Enter, opens 1 s after the Boss and all other Enemies are gone; keys are ignored during that second
- [ ] Killing the Stage 18 Boss wins at once; other Enemies are discarded without Points
- [ ] A Break ends Focus and the Grace Period; Lives, Points and Streak carry over
- [ ] Words per minute leaves out Breaks
- [ ] The stage progress strip ends in a hexagon that lights with the Boss
- [ ] The rule of ticket 10 for ending a Stage is gone
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
