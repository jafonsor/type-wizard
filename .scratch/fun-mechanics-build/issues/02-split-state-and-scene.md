# 02: Smaller state and scene modules

**What to build:** A prefactor with no change in play: the game state module and the scene module are split by concern (such as spawning, typing, scoring, Hits and Round end, Camera and animation records, HUD), so that later tickets each touch a small part.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 19, 20)

**Blocked by:** 01 (Tiers become Stages)

**Status:** done

- [x] Spawning, typing, scoring, Hits and Round end, and the Camera and animation records can each be read and changed apart; the HUD is apart from the world in the scene builder
- [x] No behaviour changes: the existing tests pass with their expectations unchanged, and a seed gives the same Round
- [x] The module comments and the README layout describe the new split
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules

## Comments

2026-12-01, reviewed and closed.

- No test file changed. Gates, with a forced rebuild of our derivations: `common-test` 586 cases, `renderer-test` 36, no failures, no warnings in our modules.
- Browser (headless Chrome, built page): the builds before and after gave 527 equal recorded states and 146 byte-identical screenshots.
- With the Camera's and Cursor's "keep the record" guards broken on purpose, 5 cases fail. Drawing the Hit flash under the HUD instead of over it fails none: no test pins that order (as before this ticket).
