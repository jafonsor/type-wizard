# 01: Zoom out and denser spawning

**What to build:** The game opens zoomed out so more Enemies fit on screen, and Tiers are longer with a denser spawn rate. Enemies still appear just beyond the new view.

**Source:** `.scratch/game-improvements/spec.md` (sections 1 and 5)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Default world height is 26 (range 8 to 60), and Enemies still spawn just beyond the new view
- [ ] Default Enemies per Tier is 100 (range unchanged) and the spawn ramp spans 100 spawns before it resets each Tier
- [ ] Default spawn interval ramps from 2 s to 0.7 s
- [ ] Settings tests and any state tests that assume the old defaults are updated
- [ ] Notes what happens to browsers with already-saved settings (stored values win until Reset)
