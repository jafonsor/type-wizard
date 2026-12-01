# 11: Extra Enemies and Furthest Stage

**What to build:** The late Stages add Extra Enemies on top of their pace, and the game remembers the Furthest Stage and a win.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 16, 18)

**Blocked by:** 06 (New saved progress), 10 (Eighteen paced Stages)

**Status:** ready-for-agent

- [ ] The Stage table gains the extra letters column; Extra Enemies come as spec section 4 says, with Words of a random length from the Extra Enemy letter settings, without delaying paced spawns
- [ ] The Furthest Stage is saved the moment a Stage is reached, and a win the moment the Round is won
- [ ] The start page and the Round Summary show the Furthest Stage, or the win once any Round was won; neither shows before the first Round
- [ ] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
