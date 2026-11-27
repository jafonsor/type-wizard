# 01: Calmer Camera

**What to build:** The Camera slides less and more slowly when Focus begins, and when a Focused Word is not fully on screen it moves only far enough to bring the Word just inside the edge. Players with saved settings get the new defaults too.

**Source:** `.scratch/calmer-view/spec.md` (sections 2 and 4), ADRs 0002 and 0004

**Blocked by:** None (can start immediately)

**Status:** done

- [x] Defaults: `cameraFollow` 0.1, `cameraTimeConstant` 0.6, `cameraInset` 0.1, `spawnRadius` 0; ranges unchanged
- [x] The bring-into-view shift is, per axis, the smallest shift from the default view that puts the whole Word text at least `cameraInset` inside the edge, and zero if it already is, whether or not the Enemy's centre is inside the view
- [x] Per axis the shift is still the larger of the follow shift and the bring-into-view shift, clamped by `playerMargin`; the target is fixed at Focus, held, and eased back on the same exponential curve
- [x] Settings version 3: in a version 2 record each of the four stored old defaults moves on its own and any other value is kept; a version 1 record goes through both steps; a version 3 record is not migrated
- [x] Tests cover a Word cut by each edge (including with the Enemy's centre inside the view), a fully inside Word getting only the follow shift, and each migration case

## Note

The new `spawnRadius` default lands here, ahead of ticket 02, so that one version step carries all four defaults.

## Comments

`Game.State.cameraTarget` now takes the Enemy and brings the rectangle of its Word's text into view (`Game.Layout.wordTextSize`, centred `wordOffset` below the Enemy; `wordPlateSize` is derived from the same size and the Scene draws with the same constants). `Game.Settings` is version 3 with the step `moveCalmerDefaults`; both steps share `moveDefaults`.

Criterion to mechanism (`common/test`; "settings" and "settings migration" are in `Main.hs`, the rest in `CameraTests.hs`). 24 broken variants of the rules and defaults, applied one at a time to a copy of the sources and run natively, each turned `common-test` red.

- Defaults and ranges: "the calmer-view defaults ...", "the Camera follow setting: default and range ...", "the calmer-view ranges are unchanged", and "shipped defaults: Camera follow 0.1, time constant 0.6, inset 0.1".
- Smallest shift that puts the whole text inside the inset, whatever the Enemy's centre does: the "target" and "cut" groups, with "the text brought into view is the one the Scene draws".
- Larger of the two shifts, `playerMargin` clamp, fixed at Focus, held, eased back: the "follow", "margin", "hold", "retarget" and "easing" groups.
- Version 3 and migration: "the stored JSON carries version 3"; "version 2 to 3: ..." (each moves on its own, whatever the other three hold; customised, near and new values kept; every other setting kept; missing keys); "the record a version 2 build stored on a first visit loads as the current defaults" (copied from a browser); the three "a version 1 record ..." rows (both steps, customised values, the `intervalStart` exception); "a version 3 record is not migrated"; "a value set back to an old calmer default after the migration stays".
- Cut by each edge, inside Words, migration cases: the "cut" group and the rows above. A Word cut by the top edge cannot have its Enemy's centre inside the view (the Word hangs below the Enemy), so that edge is tested with the centre outside, plus a top text in the inset zone with the centre inside.

**Browser** (headless Chrome 1200x800 over CDP; the build of 6fd256c and then this one, served on one origin with the same profiles; no page errors):

- A profile that only opened the old build held version 2 with 1, 0.25, 0.25 and 2. In the new build it held version 3 with 0, 0.1, 0.6 and 0.1, nothing else in the record changed, and the Settings boxes showed the new values.
- A profile with Camera follow 0.4 and starting Lives 5 set on the old Settings page kept both, and moved the other three, also after a reload.
- In the new build the four old values set again survived a reload at version 3.
- A seeded version 1 record loaded as version 3 with the new values and world height 26.

**Does the Word stay in the held view?** Once wholly inside, it leaves only if it is not inside where the Enemy parks. Probed with the real `cameraTarget` (Word lengths 3 to 8, every whole degree, Focus distances from contact to the current spawn circle with `spawnRadius` 5):

- Shipped defaults, aspects 0.3 to 5: never. `playerMargin` 3 or 2.16, over aspects 0.46 to 32:9, heights 8 to 60, follow 0 to 0.6, inset 0 to 6: never.
- Margin 2: cut by up to 0.12 units. Margin 1.5: up to 0.55. Margin 1: up to 0.99.
- Margin 1 and otherwise the defaults: at the sides of views square or narrower (0.09 at 1:1, 0.66 at 0.46, 0.88 at 0.3) and at the bottom of very wide ones (0.17 at 32:9, 0.29 at 5:1); none at 4:3, 16:10, 16:9 or 21:9. Example: aspect 0.46, an 8 letter Word straight to the right at 8.85 units, left edge cut 0.06.

No rule was added for this; the `Game.State` header and the README state the condition.

**To review**

- Where the two shifts point opposite ways (possible only with a large inset in a low view), "the larger" is read as the larger magnitude.
- Where the text does not fit between the two insets (narrow or low views at extreme settings), the shift centres it. The spec does not cover this.
- ADR 0002 speaks of a Word "not fully on the default view"; the spec and this ticket measure to the inset, so a Word on screen but within `cameraInset` of an edge is shifted too. The latter is implemented.
- Until ticket 02, `spawnRadius` 0 puts Enemies on the circle through the view's corners, so near a corner one can appear partly on screen. The two ring tests in `StateTests` that assumed the old default were adjusted; ticket 02 replaces them.
- The `playerMargin` clamp still leaves a far Word off screen at Focus (at 16:9, straight above on the spawn circle: 12.8 needed, 10 allowed), as the spec allows.

**Gates:** `nix build .#haskell-nix`, `common-test` Cases: 532 Tried: 532 Errors: 0 Failures: 0, `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0; every package derivation force-rebuilt with no warnings.

**Review.** Gates rerun by the reviewer: common-test 532, renderer-test 36, 0 `.hs` warnings after forced rebuilds. Flipping the Word's offset in `cameraTarget` and dropping the `cameraInset` migration step together turned 22 cases red. The browser script was rerun on fresh profiles and passed. ADR 0002 now measures to the inset, as the spec does.
