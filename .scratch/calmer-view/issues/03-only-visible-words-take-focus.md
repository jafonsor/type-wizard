# 03: Only Visible Words take Focus

**What to build:** Typing selects only Enemies whose Word the Player can at least partly see.

**Source:** `.scratch/calmer-view/spec.md` (section 3), ADR 0003

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] A Word is Visible when its text overlaps, by more than an edge, the rectangle the screen shows at the key press (the Camera's current centre, which may be mid-slide, `worldHeight` high, current aspect); the HUD and page controls do not hide a Word
- [ ] With nothing Focused, a letter picks the closest Enemy among those with a matching Visible Word (ties as before)
- [ ] A letter that matches only hidden Words changes nothing: no Keystroke, no Typo, Streak and Accuracy untouched
- [ ] Focus lasts until the Kill or Tab even if the Word leaves the screen
- [ ] The start letter rule for spawns still counts every Enemy's Word, hidden ones included
- [ ] Tests cover hidden, partly visible and fully visible Words, a nearer hidden match losing to a farther Visible one, and visibility following the Camera mid-slide; older tests that Focus an off-screen Enemy are updated
