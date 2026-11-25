# 01: Zoom out and denser spawning

**What to build:** The game opens zoomed out so more Enemies fit on screen, and Tiers are longer with a denser spawn rate. Enemies still appear just beyond the new view.

**Source:** `.scratch/game-improvements/spec.md` (sections 1 and 5)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] Default world height is 26 (range 8 to 60), and Enemies still spawn just beyond the new view
- [x] Default Enemies per Tier is 100 (range unchanged) and the spawn ramp spans 100 spawns before it resets each Tier
- [x] Default spawn interval ramps from 2 s to 0.7 s
- [x] Settings tests and any state tests that assume the old defaults are updated
- [x] Notes what happens to browsers with already-saved settings (stored values win until Reset)

## Comments

**Saved settings (investigated).** `Frontend.Page` loads settings once via `Frontend.Storage.loadSettings` (`decodeSettings` on the `typewizard.settings` text) and writes the whole record back through `storeSettings` on every change of the settings signal. `Game.Settings.settingsFromValue` starts from `defaultSettings` and reads field by field (`fromObject`): a key that is present and well-typed wins (then clamped to its range), a missing or wrong-typed key keeps the new default. So there is no all-or-nothing override: a partial record gets the new defaults for the keys it lacks, and a complete record keeps every stored value. Because the page stores every field of the record on any edit (`settingsToValue` writes all of `fields`), a browser whose settings were ever saved holds all four values (`worldHeight` 20, `enemiesPerTier` 50, `intervalStart` 3, `intervalEnd` 1) and keeps playing with the old numbers until "Reset" (group or all) is pressed; a browser that never saved anything gets the new defaults (wrong in practice, see the correction below). A stored `intervalEnd` above the stored `intervalStart` is clamped as before. No migration was built (`version` stays 1, `migrations` is empty).

**Correction (2026-11-25, ticket 07).** The page does not wait for an edit: `Frontend.Page` also writes the record when it loads it, so any browser that merely opened the old game holds all the old defaults (measured with the old build, commit 35c99a8: a fresh profile's first visit with no edit stores all 35 of its settings and `version` 1). Only a browser that never opened the game started from the new defaults. The decision not to migrate was reversed the same day: ticket 07 (`07-migrate-saved-old-defaults.md`) stores `version` 2 and moves stored old defaults to the new ones. What this comment says about stored values winning until Reset, and about the version, describes the build before ticket 07.

**Mechanisms per criterion.**
- World height 26, range 8 to 60: `Main.hs` "the game-improvements defaults..." and "the new defaults sit inside their ranges"; the ring: `StateTests` "at the default world height 26 and aspect 16:9 the ring lies just outside the view's corner" and "an Enemy appears on the ring" (26-high formula). `spawnRingRadius` derives from `worldHeight`, so no code change.
- Enemies per Tier 100 (range 10 to 200) and ramp: same `Main.hs` tests, plus `StateTests` "at the default settings the ramp spans 100 spawns: ..." which runs a Round at `defaultSettings` (Lives raised only so it survives) and pins `spawnInterval` 2 at spawn 1 and 0.7 at spawn 100, Tier 3 holding exactly 100 spawns, spawn 101 being Tier 4's first. The existing ramp/tier tests pin their own `tinyCfg`.
- Interval 2 to 0.7: same `Main.hs` tests (bounds 0.5 to 10 and 0.2 to `intervalStart`).
- Tests that assumed old defaults were updated: `Main.hs` (reset Camera 26, `intervalEnd` cap 2), `StateTests` (ring), `SceneTests` (Camera 26, HUD bounds derived from `worldHeight`), `CameraTests` (`cfg` pins `worldHeight = 20` to keep its round-number geometry).
