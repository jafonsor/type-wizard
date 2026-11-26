# 02: Words drawn above squares, nearest on top

**What to build:** No Enemy square covers any Word, and when Words overlap, the one whose Enemy is closer to the Player is on top and readable. Words stay below their Enemies.

**Source:** `.scratch/game-improvements/spec.md` (section 2; Draw Order in the glossary)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] Within the world, Enemy squares are drawn first, then all Words, then kill animations, so flying Plus Signs and Shots are never hidden by a Word
- [x] Words are ordered farthest to nearest from the Player each frame, ties broken by Enemy id
- [x] Each Word has an opaque backing plate in the background colour sized to its text, so a nearer Word hides a farther one cleanly
- [x] Typed and Lock letter colouring on the Focused Word is unchanged
- [x] Scene tests cover the draw order, the plates and the tie-break

## Comments

Criterion to mechanism (all in `common/test/SceneTests.hs` unless noted; `Game.Scene.buildScene`, `wordsFarthestFirst`, `wordNodes`; `Game.Layout.wordPlateSize`, `wordPlatePadding` = 0.1, `glyphAdvance` = 0.6):

- Squares, then Words, then kill animations: "Draw Order: all Enemy squares, then all Words (plate then Text), in that order in the world" (kinds `SSS PTPTPT`) and "Draw Order: kill animations come after every Word, so a plate never hides a flying sign" (`SPT` then the kill nodes). The Cursor (ticket 04) goes at the marked spot between Words and kill nodes in `buildScene`.
- Farthest to nearest, ties by Enemy id: "Draw Order: Words go farthest from the Player first, nearest last", "... ties on the distance go to the lower Enemy id first" (also with ids out of list order), "... the order is read from the Enemies' positions each frame, not from spawn order". Ties are distances equal to a millionth of a unit, as in the Focus choice.
- Opaque plate sized to its text: "a backing plate precedes each Word: background colour, full alpha, sized to the text, centred on it" (width 0.6 x 0.9 x letters + 2 x 0.1, height 0.9 + 0.2, same centre as the Word) and "the plate follows the background colour setting".
- Typed and Lock colouring unchanged: the existing "letters: ..." tests still pass, re-pointed at the Word by Enemy (`focusColoursWith`).
- Existing per-Enemy interleaving tests were rewritten for the new order (counts are now 4 + 3 per Enemy; squares in spawn order; Words matched as a set of (word, position)).
- Renderer: `static/src/js/renderer.js` writes `vec4(rgb * a, a)` and blends with `ONE, ONE_MINUS_SRC_ALPHA`; at alpha 1 that is a plain overwrite, so no renderer change was needed. Instances are drawn in packed order in one call, so list order is depth.

Browser verification: headless Chrome 1200x800 over raw CDP, Enemies slowed and parked around the Player. A square overlapping another Enemy's Word and two overlapping Words were found from the hook state; the zoomed screenshot shows the Word plates hiding the squares and the Player behind them, and of two overlapping Words (biw nearer, koj farther) the nearer is whole and the farther is clipped by its plate. A Word's plate also hides the dot grid and the Player behind it (the plate is the background colour, as specified).

**Code review (2026-11-25).**

- Accepted: each backing plate reached 0.05 units into the bottom of its own Enemy's square. The one padding is now two, `wordPlatePadX` 0.1 and `wordPlatePadY` 0.05, so the plate stops at the square's bottom edge (test "a plate never covers its own Enemy's square", seen red with the vertical padding at 0.1). This replaces `wordPlatePadding` above.
- Accepted: the Words' order and the Focus choice now share `distanceKey`.
- Accepted in part: `glyphAdvance` repeats the renderer's `glyphAspect`. A test now pins the two together. Declined: exporting it through `Renderer`, because that interface is fixed by the original spec and the game must not import `Renderer.Internal`.

**2026-11-26.** "Opaque" is superseded by ticket 08 (`08-lower-words-see-through-plates.md`): a plate is the background colour at `wordPlateOpacity` (default 0.5), so a nearer Word dims what is behind it instead of hiding it, and a Word is centred 1.25 below its Enemy. The order and the plate's size are unchanged.
