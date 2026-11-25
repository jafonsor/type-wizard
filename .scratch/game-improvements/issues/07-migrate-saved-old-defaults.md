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
