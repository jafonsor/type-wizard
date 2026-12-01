# 02: Smaller state and scene modules

**What to build:** A prefactor with no change in play: the game state module and the scene module are split by concern (such as spawning, typing, scoring, Hits and Round end, Camera and animation records, HUD), so that later tickets each touch a small part.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 19, 20)

**Blocked by:** 01 (Tiers become Stages)

**Status:** ready-for-agent

- [ ] Spawning, typing, scoring, Hits and Round end, and the Camera and animation records can each be read and changed apart; the HUD is apart from the world in the scene builder
- [ ] No behaviour changes: the existing tests pass with their expectations unchanged, and a seed gives the same Round
- [ ] The module comments and the README layout describe the new split
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
