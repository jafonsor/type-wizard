# 05: Live settings panel

**What to build:** In the local build, a button on the game page opens the settings as a panel that pauses the Round. Changed values apply to the same Round.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 17)

**Blocked by:** 02 (Smaller state and scene modules), 04 (Settings in a local build only)

**Status:** ready-for-agent

- [ ] Opening the panel pauses the Round with the field visible; after closing it, a key or click resumes
- [ ] The panel is the same page as the one reached from the start page; keys typed into its fields never reach the game
- [ ] Settings are no longer fixed at Round start: a new value applies the next time the game reads it, and nothing already created is rebuilt
- [ ] Enemy speed, colours and view apply at once; spawn timing, counts and Word length from the next spawn; Shots and Plus Signs already out keep their values; Starting Lives from the next Round
- [ ] A shorter time between spawns never releases a burst of overdue Enemies
- [ ] The deployed build has neither the button nor the panel
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
