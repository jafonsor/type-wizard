# 04: Cursor around the Focused Enemy

**What to build:** When an Enemy gets Focus, a pair of square brackets animates around it, giving clear feedback on which Enemy is being typed.

**Source:** `.scratch/game-improvements/spec.md` (section 4; Cursor in the glossary)

**Blocked by:** 02 (the Cursor draws after the Words)

**Status:** ready-for-agent

- [ ] `[` and `]` brackets appear left and right of the Focused Enemy's square, follow it as it moves, and are drawn after the Words and before kill animations
- [ ] On Focus they snap in from `cursorSnapScale` times the rest gap to rest over `cursorSnapTime` (quadratic ease-out), then breathe by `cursorPulseAmount` with period `cursorPulsePeriod`
- [ ] Typed colour while Focused, Lock colour while Locked, gone immediately when Focus ends, and no Cursor on a dying Enemy
- [ ] Tab to another Enemy restarts the animation on the new Enemy
- [ ] The four new Animation settings exist with defaults 0.15 / 2.5 / 0.06 / 0.8 and the ranges in the spec
- [ ] The Cursor start is a start-time record in the game state, created and cleared by the step and evaluated by the builder, with tests at chosen times
