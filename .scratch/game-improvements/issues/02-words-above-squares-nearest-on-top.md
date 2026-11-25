# 02: Words drawn above squares, nearest on top

**What to build:** No Enemy square covers any Word, and when Words overlap, the one whose Enemy is closer to the Player is on top and readable. Words stay below their Enemies.

**Source:** `.scratch/game-improvements/spec.md` (section 2; Draw Order in the glossary)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Within the world, Enemy squares are drawn first, then all Words, then kill animations, so flying Plus Signs and Shots are never hidden by a Word
- [ ] Words are ordered farthest to nearest from the Player each frame, ties broken by Enemy id
- [ ] Each Word has an opaque backing plate in the background colour sized to its text, so a nearer Word hides a farther one cleanly
- [ ] Typed and Lock letter colouring on the Focused Word is unchanged
- [ ] Scene tests cover the draw order, the plates and the tie-break
