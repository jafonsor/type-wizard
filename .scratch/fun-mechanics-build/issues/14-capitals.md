# 14: Capitals

**What to build:** Every Word of a Mini-boss (and of a Boss, once built) starts with a capital, and case must match. Two red lines keep a player from getting stuck.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 5)

**Blocked by:** 13 (Mini-bosses)

**Status:** ready-for-agent

- [ ] Each list Word starts with a capital; other Words stay lowercase
- [ ] Case must match on every Word: the wrong case is a Typo when Focused, and with nothing Focused matches only the same case
- [ ] The key shim reports letters as typed and the Caps Lock state; Shift alone is not a Keystroke; Ctrl, Meta and Alt keys and dead keys stay ignored
- [ ] A capital and its lowercase are one start letter
- [ ] "HOLD SHIFT FOR CAPITALS" shows as spec section 5 says, for 2 s, and the press counts as neither Typo nor Keystroke
- [ ] "CAPS LOCK IS ON" shows during play while Caps Lock is on, in place of the other line
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
