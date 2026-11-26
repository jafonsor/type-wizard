# 05: Slower, uncapped Plus Signs

**What to build:** After a Kill the Plus Signs take longer to reach the Player, and every Point gets its own sign however large the Bonus.

**Source:** `.scratch/game-improvements/spec.md` (section 6, first half)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] Default Plus Sign fly duration is 1.0 s and hold is 0.15 s; the random stagger is unchanged
- [x] The `plusDrawCap` setting is removed (field, range and the clamp when a Kill is created), and a Kill draws one sign per Point
- [x] A saved settings record that still contains `plusDrawCap` loads without error
- [x] Animation and settings tests are updated, with the cap cases removed and a large-Bonus Kill drawing all its signs

## Comments

Criterion to mechanism (`common/src/Game/Settings.hs`, `common/src/Game/State.hs` kill creation; tests in `common/test/AnimationTests.hs` and `common/test/Main.hs`):

- Defaults fly 1.0 s, hold 0.15 s, stagger unchanged: `defaultSettings` now has `plusFlyDuration = 1`, `plusHold = 0.15` (ranges 0.1-2 and 0-1 unchanged; the existing "every number field's default is within its min and max" test covers them); `plusMaxDelay` in `Game.Layout` untouched. Tests: "the default timings are fly 1.0 s, hold 0.15 s and a stagger of up to 0.15 s", records "a Kill creates one record ..." (0.12, 0.15, 1), "the end is the last sign's end ...", plus the fly/hold cases re-timed.
- `plusDrawCap` removed: record field, default, `fields` entry (so its range) and the `min points (max 0 cfg.plusDrawCap)` clamp are gone; `drawSigns` is given `points`. Tests: "Bonus 40 (Streak 400) pays 41 Points and draws all 41 signs", "there is one sign per Point at every Streak" (up to Streak 999 giving 101), "the offsets are the record's ..." now 41 signs; the numbers count test says 25 numbers and 14 colours.
- Saved record with `plusDrawCap` loads: `fromObject` reads only known keys, so the unknown key is ignored. Test: "a saved record that still holds the removed plusDrawCap loads, ignoring it". The codec round trip test now edits `plusSpreadRadius` instead of the removed field.
- Tests updated: cap cases replaced as above; `common-test` Cases: 400 Tried: 400 Errors: 0 Failures: 0; `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0.

Browser verification: headless Chrome over CDP (`/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/67f39ac5-7e87-4392-ab31-114d11c5653b/scratchpad/check05.mjs`), shipped build on port 8765, `?hook`, seeded `typewizard.settings` with `plusDrawCap: 5` and `typewizard.save` with Streak 399. (a) The app loaded and reached Running with Streak 399. (b) After one Kill the hook showed `roundPoints` 41 and `plusSigns` 41 (the old cap was 30). (c) Signs were visible from 0.116 s to 1.391 s of the poll, a span of about 1.28 s (expected 1.15 to 1.3 s between arrival and the last sign vanishing). (d) The Settings page has no "draw cap" field, and the stored record after load no longer contains `plusDrawCap`. Screenshots: `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/67f39ac5-7e87-4392-ab31-114d11c5653b/scratchpad/05-signs-all.png`, `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/67f39ac5-7e87-4392-ab31-114d11c5653b/scratchpad/05-settings.png`.

**Superseded in part (2026-11-26, ticket 09).** The first criterion's "the random stagger is unchanged" no longer holds: the random delay of up to 0.15 s and `plusMaxDelay` are gone, and a Kill's signs leave one by one (settings `plusStagger` and `plusStaggerMax`; spec section 6). The settings count above has moved on too (28 numbers). Fly, hold and the missing draw cap stand.
