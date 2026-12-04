# 14: Capitals

**What to build:** Every Word of a Mini-boss (and of a Boss, once built) starts with a capital, and case must match. Two red lines keep a player from getting stuck.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 5)

**Blocked by:** 13 (Mini-bosses)

**Status:** done

- [x] Each list Word starts with a capital; other Words stay lowercase
- [x] Case must match on every Word: the wrong case is a Typo when Focused, and with nothing Focused matches only the same case
- [x] The key shim reports letters as typed and the Caps Lock state; Shift alone is not a Keystroke; Ctrl, Meta and Alt keys and dead keys stay ignored
- [x] A capital and its lowercase are one start letter
- [x] "HOLD SHIFT FOR CAPITALS" shows as spec section 5 says, for 2 s, and the press counts as neither Typo nor Keystroke
- [x] "CAPS LOCK IS ON" shows during play while Caps Lock is on, in place of the other line
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

None added or changed (no ranges or sentences to review). The 2 s of the capitals line is fixed (spec section 17), `Game.Layout.capitalsHintTime`.

### Decisions and questions for the owner

1. **Place of the red line.** The Charge does not exist yet (a later ticket), so the capitals line sits 1.4 HUD units above the "Streak N" line, bottom-centre, 1 high, in red (1, 0.2, 0.2). When the Charge comes, the line goes above it. It shows while the Round is in play (`Running`, paused included), not on the Round Summary; the menus have no such line yet ("during play and on menus": menus are later tickets).
2. **Caps Lock before the first key.** A browser tells the Caps Lock state only on a key or mouse event, so the shim reports it at the first keydown it sees, and again when it changes. A Caps Lock turned on before the first key press therefore shows the line only after that key. (A key with Ctrl, Meta or Alt held also reports it, since the check comes before those are filtered; the key itself is still ignored.) Pressing the Caps Lock key itself is reported as `Other`, like any key that is no Keystroke, and any key resumes a paused Round as before.
3. **What "a capital and its lowercase are one start letter" also changed.** `Game.Words.startLetter` lowercases, and `drawWord` reads the carried Words in lowercase, so "Apple" carried also keeps "apple" (or a lowercase Word with the same letters) from being drawn.
4. **Where the capital is made.** In `Core.drawListWord`, the one function that draws a list's Word (Mini-bosses now, Bosses later). The bag keeps the lowercase Word of the list, so the bag's rules and `check-words` are untouched.
5. **The hint is drawn only while nothing is Focused**, in two places (the Focus clears `capsHintAt`, and `capsLineAt` checks the Focus), so a line cannot come back when the Focus ends within the 2 s.
6. **Hand-made lists in older tests stay lowercase** (`miniAt` in `MiniBossTests`): they test other rules, and a hand-made Word is typed as it stands.

### Verification

See the commit's report; the shim was also run on a fake `window` (`a`, `A`, Shift alone, a dead key, Ctrl/Alt/Meta letters, Caps Lock on and off) and the built page driven in headless Chrome.

### Review, 2026-12-03

Criteria checked against the tests, the mutation results and the browser notes in the report; gates ran once (common-test 793, renderer-test 37, no warnings in our modules, check-builds passes). Mutation checks: eight mutants caught (two needed a stronger test, added); one equivalent mutant (hint on any press); one unproven (lowercase compare in `drawListWord`'s relaxed branch, probably unreachable). The shim's JS has no automated test in the repo (checked on a fake `window` in node only). For the owner: the red line sits 1.4 HUD units above the Streak until the Charge exists (ticket 22 moves it above the Charge); Caps Lock is unknown until the first key event; a real Caps Lock key and the local build were not driven. Closing commit: Add capitals: every list Word starts with a capital, case must match, and two red lines help.
