# 17: Winning screen and Round Summary

**What to build:** The rest of a Round's screens move to the canvas: winning, the Round Summary and the paused notice.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 16)

**Blocked by:** 16 (Typed menus: start page and Break)

**Status:** ready-for-agent

- [ ] The winning screen opens 1 s after the final Boss dies: "Round won", the ship ringed by 18 darts, and `summary`
- [ ] The Round Summary shows the Stages passed, how the Round ended, the Furthest Stage, Points, words per minute, Accuracy, Kills, Longest Streak and Streak, with `again` and `start`
- [ ] Enter no longer plays again; Escape on either screen leaves to the start page
- [ ] The paused notice is drawn on the canvas and behaves as before
- [ ] Of the web page elements, only the local Settings page, its panel and button, and the "cannot be drawn" error remain
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
