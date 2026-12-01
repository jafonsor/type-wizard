# 24: Freeze and push back

**What to build:** The other two Powers act on the Enemies around the Player, within a reach set by the Charge Level and shown as circles.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 12, 15, 16)

**Blocked by:** 23 (Power Enemies: restore and double Points)

**Status:** ready-for-agent

- [ ] The four kinds are drawn in shuffled sets of four
- [ ] Freeze stops every Enemy whose centre is in reach for 4 s; a frozen Enemy cannot Hit and shows an ice-blue hexagon; gaining it again adds time
- [ ] Push back slides every Enemy in reach 6 units away over 0.3 s, off screen if that takes it there; a Focus survives
- [ ] Mini-bosses and Bosses are affected; Enemies arriving later are not; effects end at the Break
- [ ] While such a Power Enemy lives, the reach circles show as spec section 12 says
- [ ] A snowflake timer shows the longest freeze left
- [ ] Reaches, freeze time and push distance are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
