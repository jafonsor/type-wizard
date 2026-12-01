# 25: Bombs

**What to build:** Bombs are bought in the Trader Outpost and fired with Enter through a Bomb Challenge on a paused field; typing it faster removes Enemies farther out.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 9, 14, 16)

**Blocked by:** 24 (Freeze and push back)

**Status:** ready-for-agent

- [ ] `bomb` costs 25 Points plus 15 per Bomb bought; at most 2 are held, shown at the top left with "Enter", and unused ones end with the Round
- [ ] Firing, the pause, the Challenge and its screen follow spec sections 14 and 16; Tab does nothing, and losing window focus holds the Challenge and its clock
- [ ] A Typo, even on the first key, sets the Bomb off at once at the lowest range
- [ ] Challenge Words build the Streak, award no Points, count for Accuracy and words per minute, and add no Kill or Charge; they take nothing from the Word bags
- [ ] The range circle follows the speed so far; the blast and its radius follow spec section 14
- [ ] Bombed Enemies pay as spec section 7 says and are not Kills; a Bolt Enemy gives nothing and a Power Enemy no Power; Mini-bosses and Bosses survive
- [ ] Stage clock, Grace Period, Charge and all timers hold during the Challenge
- [ ] Price, number held, Challenge Words and range values are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
