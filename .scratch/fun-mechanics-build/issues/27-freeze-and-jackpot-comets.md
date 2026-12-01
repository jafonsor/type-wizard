# 27: Freeze and Jackpot Comets

**What to build:** The other two Comet kinds: Freeze stops the Enemies around it, and Jackpot doubles what they award.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 13, 15, 16)

**Blocked by:** 26 (Shockwave Comet)

**Status:** ready-for-agent

- [ ] `freeze` and `jackpot` are unlocked, bought and ranked like `shockwave`; the bought kinds share each Stage's 2 Comets evenly in shuffled order
- [ ] Freeze stops for 3 s plus 1 per rank; Jackpot doubles awards for 4 s plus 2 per rank, Bolts and bombed Points included, never the Comet's own pay
- [ ] Jackpot and the double Points Power stack to four times; repeating an effect adds time; what is left ends at the Break
- [ ] An Enemy under a Jackpot shows four gold diamonds; the ×2 and snowflake timers cover the Comet effects
- [ ] Their numbers and prices are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
