# 12: HUD layout and Stage progress

**What to build:** Today's HUD moves to its new places, and a strip at the top shows how far the current Stage has got. Layout D of the HUD prototype named in the spec is the reference.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 16)

**Blocked by:** 07 (Pixel text and the 35-unit view), 10 (Eighteen paced Stages)

**Status:** ready-for-agent

- [ ] Points are large at the top left; Lives are under the Player, empty ones outlined; the Streak Meter is ten squares above the Player showing the share filled, whatever the group size, with the Bonus beside it; the Streak is at the bottom centre
- [ ] The top centre shows the Stage number in its colour and a segment per Wave, each lighting as reached; the Menu control stays usable beside it
- [ ] The "Esc: menu" hint is gone
- [ ] Nothing overlaps at narrow and wide window sizes
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
