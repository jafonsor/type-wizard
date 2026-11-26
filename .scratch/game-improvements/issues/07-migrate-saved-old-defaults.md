# 07: Saved old defaults move to the new defaults

**What to build:** A browser that opened the game before this feature gets the new zoom, spawning and Plus Sign timings without pressing "Reset all". Settings the Player changed are kept.

**Source:** `.scratch/game-improvements/spec.md` (section 5). Decided on 2026-11-25, replacing "no migration is planned": the page writes the whole settings record on every load, so every browser that ever opened the game holds all the old defaults, not only those where a setting was edited.

**Blocked by:** 06

**Status:** done

- [x] The settings record is stored with version 2
- [x] Loading a version 1 record moves each of these to its new default when the stored value equals the old one, each independently: `worldHeight` 20 to 26, `enemiesPerTier` 50 to 100, `intervalStart` 3 to 2, `intervalEnd` 1 to 0.7, `plusFlyDuration` 0.5 to 1.0, `plusHold` 0.1 to 0.15
- [x] Any other stored value is kept, for these six and for every other setting; a missing key takes the current default and `plusDrawCap` is ignored
- [x] The migration never changes a customised value indirectly: with a customised `intervalEnd` above 2 and `intervalStart` still at 3, `intervalStart` stays 3, because moving it would clamp the customised end
- [x] A version 2 record is not migrated: a value set back to an old default afterwards stays
- [x] Verified in a real browser: a profile that opened the old build shows the new values in the new build, keeps a customised value, and stores version 2

## Comments

`common/src/Game/Settings.hs`: `currentVersion` is 2 and `migrations` holds one step, `moveOldDefaults` (the table of old and new values, and the `intervalStart` exception). The tests are in `common/test/Main.hs`, "settings migration" unless noted. Each broken rule below was applied on its own, `common-test` was run and went red, and the file was restored.

Criterion to mechanism:

- Stored with version 2: "the stored JSON carries version 2" (settings tests). Red with `currentVersion` left at 1.
- The six move, each on its own: "each old default moves to its new default", "each moves on its own, whatever the other five hold", "the record a version 1 build stored on a first visit loads as the current defaults" (the exact text the old build wrote). Red with no step, with `plusHold` left out, with a wrong new value, and with an all-or-nothing rule. The old build writes some numbers as the exact binary value (`plusHold` as `0.1000000000000000055511151231257827021181583404541015625`), so the step compares `Double`s; comparing the decimals turns the old-record test red.
- Other values kept, missing keys, `plusDrawCap`: "each customised value is kept, whatever the other five hold", "a value near an old default is not the old default", "every other setting is kept: a fully customised record", "every other number is kept, even when it equals one of the old defaults", "a missing key takes the current default", "plusDrawCap in a version 1 record is ignored", and "a saved record that still holds the removed plusDrawCap loads, ignoring it" (settings tests). Red when a value is moved whatever it holds, when a seventh setting is moved, when a missing key takes the old default, and when `plusDrawCap` rejects the record.
- No indirect change: "intervalStart stays at 3 when moving it would clamp a customised intervalEnd", "intervalStart moves when the new default clamps nothing" (an end of exactly 2 included), "the other settings still move when intervalStart stays". Red without the exception, with `>=` for `>`, with any customised end holding the start back, and with the exception blocking the other settings.
- Version 2 not migrated: "a version 2 record is not migrated", "a value set back to an old default after the migration stays". Red when the step also runs on version 2.
- Browser: see below.

The migrated record is stored at once, with no code change in the page: `Frontend.Page` already writes the record when it loads it. `Game.Save` (`typewizard.save`) is untouched.

**Browser verification** (headless Chrome over CDP; old build commit 35c99a8 and the new build served in turn on the same origin with the same profiles):

- A profile that only opened the old build stored `version` 1 and all its old defaults. In the new build it stored `version` 2 with 26, 100, 2, 0.7, 1 and 0.15, those six were the only shared keys that changed, `plusDrawCap` was gone, and the Settings page and the zoom showed the new values.
- A profile that set world height 30, spawn interval at end 2.5 and starting Lives 5 on the old Settings page kept all three in the new build, kept `intervalStart` 3, and moved Enemies per Tier, Plus Sign fly duration and hold. Its `typewizard.save` was unchanged.
- In the new build, setting world height back to 20 and Plus Sign hold to 0.1 survived a reload.

**Known limits** (both seen in the browser):

- A value the Player set equal to an old default on purpose is stored like the default, so it moves. Setting world height to 30 and back to 20 in the old build gave 26 in the new one.
- A version 1 build that reads a version 2 record shows its own defaults for every setting, and writes them over the record when it loads. Custom values are then lost, also for a later visit to the new build, which migrates that version 1 record. A value edited in the old build afterwards (starting Lives 5) was carried over.

A hand-written version 1 record without `intervalStart` but with an `intervalEnd` above 2 gets that end clamped to 2: the missing key takes the current default and the usual clamp applies. No build writes such a partial record.

**Whole-feature code review (2026-11-25, `main...09bb697`, before this ticket).** The accepted findings are one cleanup commit; each ticket's Comments record the ones about it. Also accepted there: stale README numbers in the Camera paragraph, a "Draw Order" section in the README, `AnimationTests.animNodes` skipping two nodes per Enemy instead of three, and the group name `capRows`. The saved-settings finding became this ticket. Declined, as older than this feature: the README's Scoring paragraph still calls the top-left and bottom-left of the HUD empty. The 13 warnings in the test modules also predate the feature.

**Final verification (2026-11-25, with the cleanup).** `nix build .#haskell-nix` with no GHC warnings in our libraries and executables; `common-test` Cases: 426 Tried: 426 Errors: 0 Failures: 0; `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0. Headless Chrome 1200x800 against the built backend:

- Zoom 26 with a faster spawn and speed seeded: about 20 Enemies, Words below their squares, plates over the Player and squares behind them, each square whole.
- Focus on a nearby Enemy: the Camera slid a quarter of the way, green brackets around the square, first letter typed colour.
- Kill at Streak 399: the drawn HUD read "Streak 400" at once while "Points" rose from 0 to 41 as the 41 signs landed; at Round end with signs flying it read 41 straight away (ticket 06, before the cleanup).
- A profile from the old build with Lives changed to 5 opened in the new build with version 2, the six new defaults and Lives 5 (before the cleanup, which does not touch `Game.Settings`).

**Second review (2026-11-25, `09bb697...9d325b1`: this ticket and the cleanup).** Accepted, folded into the cleanup commit: `distanceKey` had become an `Int`, which has 32 bits in the wasm build, so it is an `Integer` again (no native test can show this; the type is the guard); the README and `renderer.cabal` comments on who imports `Renderer.Internal`; an alias and a long comment line in `Game.Scene`. Declined: the string-keyed `intervalStart` exception in `moveOldDefaults` (a migration step is frozen); repetition and naming in the migration tests (`movedDefaults` tuples, `nearOldDefaults`, `stored`), which cost nothing outside the tests; the clamp of a hand-written partial record, noted above, since no build writes one.

**Author (2026-11-26).** The second known limit (an older build overwriting a version 2 record) is accepted for now.
