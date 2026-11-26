# Game improvements: spec

Six changes to the shipped Type Wizard game. Vocabulary is in `GLOSSARY.md` (updated with this spec: Camera, Plus Sign, Tier, and the new Cursor, Points Counter, Draw Order). Where this spec disagrees with `.scratch/type-wizard/spec.md`, this one wins. Every tunable stays a setting with a default, a min and a max.

## 1. Zoom out

- `worldHeight` default 20 to **26** (range 8 to 60 unchanged).
- The spawn ring is already derived from the view size plus `spawnRadius`, so Enemies keep spawning just beyond the new view. No other change.

## 2. Draw Order (Words above squares, nearer Words on top)

Words stay below their Enemy, centred **1.25** below its centre (was 1.0), so the Cursor's brackets (section 4) end above the top of the Word's text. The world is drawn in this order:

1. background, dot grid, Player, Streak Meter and its label
2. all Enemy squares
3. all Words, **farthest from the Player first, nearest last** (so the nearest is on top). Ties break by Enemy id. Each Word is preceded by a see-through **backing plate**, `backgroundColour` at the opacity `wordPlateOpacity`, the size of the Word's text, so a nearer Word dims what is behind it (the Player, squares, farther Words) instead of hiding it. The Word is the one currently on the Enemy, including its typed and Lock colouring, and its letters are fully opaque.
4. the Cursor (section 4)
5. kill animations (dying square, Shot, Plus Signs), so flying signs are never hidden by a plate

Distance is Enemy centre to Player centre, evaluated each frame in `buildScene` (the sort happens in the builder, not the state). The plate's width comes from the renderer's glyph advance and `wordCapHeight`; the implementer picks a small padding.

- New Colours setting `wordPlateOpacity` ("Word plate opacity"), default **0.5**, range 0 to 1. A saved record without it loads with the default; the settings version does not change.
- Decided on 2026-11-26, after the author played the feature (ticket 08): the lower Words and the see-through plates replace the offset of 1.0 and the opaque plates. The plate's size and the Draw Order are as before.

## 3. Camera slide on every Focus

- New Camera setting `cameraFollow`, default **0.25**, range 0 to 0.6.
- On a change of Focused Enemy (the existing `retarget` trigger), the target shift from the Player is, **per axis**, the larger in magnitude of (a) `cameraFollow * (enemyPos - playerPos)` on that axis and (b) the existing bring-into-view shift (`cameraTarget`), then clamped as today so the Player stays at least `playerMargin` from every edge. Both shifts point towards the Enemy, so they never conflict.
- Because (a) is proportional to the offset, the slide is smaller the closer the Enemy is. There is no minimum slide.
- Everything else is unchanged: the target is fixed when Focus begins (the Enemy then keeps moving), it holds while the Word is typed, and Focus ending (Kill or Tab) eases back to the Player. Tab only ends Focus; the next letter starts a new Focus, which retargets.
- `cameraFollow = 0` reproduces today's behaviour. `CameraTests` that assert "inside the default view leaves the target on the Player" need to use that setting or be rewritten.

## 4. Cursor

- State gains a start-time record for the Cursor: the Focused Enemy's id and the time Focus on it began. Like the other animations, the step creates and clears it and the builder evaluates it at the frame time. A new Focus restarts it, including the first letter after a Tab.
- Shape: **two square brackets, "[" on the left and "]" on the right of the Enemy's square**, each made of a vertical bar plus two short arms, drawn around the Enemy's current position every frame (it follows the Enemy).
- The brackets' lower ends are 0.75 below the Enemy's centre and the top of the Word's text is 0.8 below it (section 2), so the Cursor never crosses the Focused Word, at any moment of the snap-in or pulse.
- Geometry at rest: bar height `enemySize + 0.5`, half-gap from the centre `enemySize / 2 + 0.25`, arm length 0.25, thickness 0.1.
- Snap-in: the brackets start spread out to `cursorSnapScale` times the rest half-gap and close to rest over `cursorSnapTime` with a quadratic ease-out. After that the half-gap breathes: `1 + cursorPulseAmount * sin(2π t / cursorPulsePeriod)` times rest.
- Colour: `letterTypedColour` while Focused, `letterLockColour` while Locked. It vanishes immediately when Focus ends (Kill or Tab). A Kill draws the dying square without a Cursor.
- New Animation settings: `cursorSnapTime` 0.15 (0.05 to 1), `cursorSnapScale` 2.5 (1 to 5), `cursorPulseAmount` 0.06 (0 to 0.3), `cursorPulsePeriod` 0.8 (0.2 to 3).

## 5. Spawning

- `enemiesPerTier` default 50 to **100** (range 10 to 200 unchanged). The Tier ramp is now 100 spawns long and resets each Tier as before.
- Spawn rate: `intervalStart` 3 to **2**, `intervalEnd` 1 to **0.7**.
- Saved settings: stored values win over defaults, and the page writes the whole record on every load, so every browser that ever opened the old game holds all its old defaults. The record therefore moves to `version` 2 with a one-time migration (decided 2026-11-25, ticket 07): in a version 1 record a stored value that still equals an old default moves to the new one, and a changed value is kept.
  - The six, each on its own: `worldHeight` 20 to 26, `enemiesPerTier` 50 to 100, `intervalStart` 3 to 2, `intervalEnd` 1 to 0.7, `plusFlyDuration` 0.5 to 1.0, `plusHold` 0.1 to 0.15.
  - Any other stored value is kept, for these six and for every other setting; a missing key takes the current default and `plusDrawCap` is ignored.
  - The migration never changes a customised value indirectly: `intervalStart` stays at 3 when the stored `intervalEnd` is above 2, because moving it would clamp that end.
  - A version 2 record is not migrated, so a value set back to an old default afterwards stays.
  - The `typewizard.save` record does not change.

## 6. Plus Signs and the Points Counter

- `plusFlyDuration` 0.5 to **1.0**, `plusHold` 0.1 to **0.15**.
- **The signs leave one by one** (decided on 2026-11-26, ticket 09; it replaces the random stagger of up to 0.15 s, whose constant is gone). A Kill's n signs are numbered from 0 in the order they are created, and sign i leaves its hold after `i * gap`, with `gap = plusStagger` when `(n - 1) * plusStagger` is within `plusStaggerMax`, and `plusStaggerMax / (n - 1)` otherwise: a big Bonus squeezes the gaps so that the last sign leaves `plusStaggerMax` after the first. A single sign leaves at once. Each sign keeps its random place around the Enemy, and a seed's Words and spawn angles are unchanged.
  - New Animation settings: `plusStagger` ("Plus Sign gap (s)"), default **0.08**, range 0 to 0.5, and `plusStaggerMax` ("Plus Sign longest stagger (s)"), default **1.5**, range 0 to 5. With either at 0 the signs leave together. A saved record without them loads with the defaults; the settings version does not change.
  - The delays are fixed at the Kill from the Round's settings, and the Points Counter, the record's expiry and the signs still flying at Round end follow them.
- **Remove the draw cap.** Delete the `plusDrawCap` setting, its field, its min/max and the `min points (max 0 cfg.plusDrawCap)` clamp in `State.hs` (kill creation). One sign per Point always (a Streak of 400 draws 41 signs). Loading a saved record that still holds `plusDrawCap` must ignore the unknown key.
- Points stay exact internally: `roundPoints` rises at the Kill as now, and the Round Summary and banking read it.
- **Points Counter** (the HUD "Points" line): displayed value = `roundPoints` minus the number of Plus Signs not yet finished at the frame time. For each Kill record in flight, every sign counts as pending until the moment it ends (`t >= signEnd`), including the time before the Shot arrives. This is computed purely in the builder from the Kill records and the frame time, so no new state is needed. Each arriving sign raises the counter by one.
- Only the Points line is deferred. The HUD "Streak" count, the Streak Meter, the "+N" Bonus label and the Round Summary stay immediate. The HUD "Total" line only changes at Round end, so it has nothing to defer.
- At Round end (Phase Over) the counter shows the true `roundPoints` at once, even if signs are still flying (they finish animating as today).

## Tests to change or add

- `CameraTests`: slide fraction, per-axis max with bring-into-view, margin clamp, zero follow equals old behaviour, closer Enemy slides less.
- `SceneTests`: Word draw order and plates (farthest first, ties by id), Words after squares and before kill nodes, Cursor nodes before and after snap and in Lock, none without Focus. The Word 1.25 below its Enemy, the plate's alpha following `wordPlateOpacity`, the letters opaque.
- `CursorTests`: the brackets end above the Focused Word's text through the snap-in and a pulse.
- `AnimationTests`: signs equal Points with no cap (remove the cap cases), new fly and hold defaults, counter value at times before Shot arrival, mid-flight, after the last sign, and at Round end.
- `AnimationTests`, the stagger (ticket 09; the random delay cases go): signs leaving in creation order a gap apart, a single sign at once, the gap not stretched within the cap, the boundary where `(n - 1) * plusStagger` equals the cap, the squeeze past it, 0 gap and 0 cap, places independent of the stagger, delays fixed from the Round's settings, and the counter, expiry and Round end following them. Settings tests: the two new fields (defaults, ranges, reset, a saved record without them).
- Settings tests: new fields, removed `plusDrawCap`, changed defaults; `Debug.hs` JSON if it names the removed setting. `wordPlateOpacity`: default, range, and a saved record without it.
- Migration tests (section 5): the stored version 2, each of the six old defaults moving on its own, customised and other values kept, a missing key and `plusDrawCap`, the `intervalStart` exception, and a version 2 record left alone.

## Out of scope

Touching the Streak Meter or Bonus label timing, Total Points display, mobile or audio, any new gameplay rule.
