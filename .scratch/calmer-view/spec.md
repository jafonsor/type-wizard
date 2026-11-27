# Calmer view: spec

**Status:** done (built on 2026-11-27; open for the author: the setting sentences in ticket 04, and the open point in ADR 0001)

Three complaints from the author: Enemies take too long to show on screen, the Camera movements are too pronounced and too fast, and the settings page does not say what each value does. Decided with the author on 2026-11-27. Vocabulary is in `GLOSSARY.md` (updated with this spec: Visible Word, Focus, Camera, Keystroke, Typo, Available Letter, Repeated Letter). Where this spec disagrees with `.scratch/type-wizard/spec.md` or `.scratch/game-improvements/spec.md`, this one wins.

## Decisions this rests on

Creates:

- `docs/adr/0001-enemies-spawn-outside-the-slide-window.md`
- `docs/adr/0002-gentle-camera-that-reveals-the-word.md`
- `docs/adr/0003-only-visible-words-take-focus.md`
- `docs/adr/0004-changed-defaults-reach-saved-settings.md`
- `docs/adr/0005-every-setting-shows-its-description.md`

Amends: none. Depends on: none.

## 1. Spawning (ADR 0001)

- The **slide window** is the default view (centred on the Player, `worldHeight` high, current aspect) extended left and right by `cameraFollow * halfWidth` and up and down by `cameraFollow * halfHeight`.
- A spawn still draws one random angle. The Enemy is placed on that ray from the Player at the smallest distance where both its square and its Word's text lie wholly outside the slide window, plus `spawnRadius`. The distance therefore depends on the angle, the Word's length, the aspect, `worldHeight` and `cameraFollow`. It does not depend on where the Camera currently is.
- `spawnRadius` is now extra distance on top: default **0** (was 1), range 0 to 5 unchanged. Its label says it is extra distance.
- The **first Enemy of a Round** spawns with no wait, on the first Tick that can spawn. It must be placed using the real view aspect, not the 16:9 assumed before the page reports one. Every later spawn keeps the existing interval rule, measured from the previous spawn, including the first Enemy of each later Tier.
- Enemy speed, intervals, Tiers and the start letter rule are unchanged.

## 2. Camera (ADR 0002)

- `cameraFollow` default **0.1** (was 0.25). `cameraTimeConstant` default **0.6** (was 0.25). `cameraInset` default **0.1** (was 2). Ranges unchanged.
- `cameraInset` now measures to the **Word's text**, not the Enemy's centre. The bring-into-view shift is, per axis, the smallest shift from the default view that puts the whole text at least `cameraInset` inside the edge; zero if it already is. It applies whether or not the Enemy's centre is inside the view.
- Unchanged: per axis the shift is the larger of the follow shift and the bring-into-view shift; the `playerMargin` clamp (it wins over the inset); the target fixed when Focus begins; the hold; the ease back; the exponential curve.

## 3. Selecting Enemies (ADR 0003)

- A Word is **Visible** when its text overlaps, by more than an edge, the rectangle the screen shows at the key press: the Camera's current centre (which may be mid-slide), `worldHeight` high, current aspect. The HUD and page controls drawn over the canvas do not hide a Word.
- With nothing Focused, a letter picks the closest Enemy among those with a matching Visible Word (ties as today). If no Visible Word matches, nothing changes: no Keystroke, no Typo.
- Focus, once begun, does not depend on visibility: it lasts until the Kill or Tab even if the Word leaves the screen.
- The spawn rule for start letters still counts every Enemy's Word, hidden ones included.

## 4. Saved settings (ADR 0004)

The settings record moves to `version` 3. In a version 2 record each of these moves on its own if the stored value equals the old default: `spawnRadius` 1 to 0, `cameraFollow` 0.25 to 0.1, `cameraTimeConstant` 0.25 to 0.6, `cameraInset` 2 to 0.1. Any other value is kept. A version 1 record goes through both steps. A version 3 record is not migrated.

## 5. Setting descriptions (ADR 0005)

- Every field on the settings page, in every group, colours included, has one short sentence saying what the value does; for numbers, say what changing it does where that is not obvious.
- The sentence is always visible, small and muted, under its control, and legible in both the light and dark colour schemes.
- The sentence lives with the field's other metadata (label, bounds), so a field cannot be added without one. Check each sentence against how the code uses the value.
- Group headings, buttons and the "Saved progress" section get none.
- The implementer drafts the sentences and lists them all in the ticket for the author to review.

## Tests to change or add

- Spawning: for several angles (including straight up, down and sideways), Word lengths 3 and 8 and several aspects, the square and Word are outside the slide window and one of them touches it; `spawnRadius` adds to the distance; `cameraFollow` 0 puts the window on the view; the first Enemy spawns at once at the reported aspect and the second keeps its interval; a seed stays deterministic. The existing ring tests in `StateTests` are replaced.
- Camera: new defaults; a Word cut by each edge is brought to the inset, including when the Enemy's centre is inside the view; a fully inside Word gets only the follow shift.
- Selecting: hidden, partly visible and fully visible Words; a nearer hidden match loses to a farther Visible one; visibility follows the Camera mid-slide; a hidden-only match changes no counter; Focus survives the Word leaving the screen.
- Existing tests that Focus an Enemy placed off screen need positions or expectations updated.
- Settings: version 3, each migrated default on its own, kept values, version 1 to 3, a version 3 record left alone, and every field has a non-empty description.
- Browser check (headless Chrome, as in earlier tickets): time from Play to the first Enemy showing, and the settings page with its sentences.

## Out of scope

The first-load word list delay (`.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`), a different easing curve, and any other change to difficulty or scoring.
