# 06: New saved progress

**What to build:** Saved progress takes its new shape. Total Points is gone: the Round's Points end with the Round, while Streak and Bonus are kept.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 2, 18)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The new save holds Streak, Bonus, Bolts, Hangar ranks and switches, Comet unlocks, the Furthest Stage and whether a Round was ever won, all empty to begin with
- [ ] Today's save is migrated: Streak and Bonus are kept, Total Points is discarded, Bolts are 0
- [ ] A save from a newer version is left untouched, and that page does not save progress
- [ ] "Reset progress" clears all of it and leaves settings alone
- [ ] Total Points no longer shows on the start page, the HUD or the Round Summary, and nothing is banked at Round end
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
