# 23: Power Enemies: restore and double Points

**What to build:** Power Enemies give an effect when killed without a Typo: restoring a Life, or doubling Points for a time set by the Charge Level.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 7, 12, 15, 16)

**Blocked by:** 20 (Bolt Enemies), 22 (Charge)

**Status:** ready-for-agent

- [ ] 2 per Stage take the place of ordinary spawns, never one that is a Bolt Enemy, Mini-boss, Boss or Extra Enemy; the kinds built are drawn in shuffled sets
- [ ] Each shows a ring in its Power's colour and an icon; a Typo removes Power and mark at once, Tab keeps them, and a Hit leaves them
- [ ] The Charge Level at the Kill, its last letter included, sets the duration of double Points; restoring fills one empty Life or is wasted
- [ ] Double Points doubles every Point and Bolt award while it runs, not the Kill that fired it; gaining it again adds time; what is left ends at the Break
- [ ] A ×2 icon with a shrinking bar shows the time left at the bottom right
- [ ] The number per Stage and the durations are settings
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
