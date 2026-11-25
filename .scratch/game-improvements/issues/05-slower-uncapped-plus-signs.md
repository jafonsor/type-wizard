# 05: Slower, uncapped Plus Signs

**What to build:** After a Kill the Plus Signs take longer to reach the Player, and every Point gets its own sign however large the Bonus.

**Source:** `.scratch/game-improvements/spec.md` (section 6, first half)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Default Plus Sign fly duration is 1.0 s and hold is 0.15 s; the random stagger is unchanged
- [ ] The `plusDrawCap` setting is removed (field, range and the clamp when a Kill is created), and a Kill draws one sign per Point
- [ ] A saved settings record that still contains `plusDrawCap` loads without error
- [ ] Animation and settings tests are updated, with the cap cases removed and a large-Bonus Kill drawing all its signs
