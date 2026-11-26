# 08: Words sit lower, behind see-through plates

**What to build:** The Cursor no longer crosses the Focused Word, and the plate behind a Word no longer blacks out the Player or anything else behind it.

**Source:** `.scratch/game-improvements/spec.md` (sections 2 and 4). Decided by the author on 2026-11-26 after playing the feature: "make the word a little lower" and "make the plates transparent", half see-through, as a setting.

**Blocked by:** 07

**Status:** done

- [x] A Word is centred 1.25 below its Enemy (was 1.0), so the Cursor's brackets end above the top of the Word's text at every moment of the snap-in and pulse
- [x] New setting `wordPlateOpacity` ("Word plate opacity", Colours group), default 0.5, range 0 to 1, shown on the Settings page
- [x] Each plate is the background colour at that opacity; the Word's letters stay fully opaque; the plate's size and the Draw Order are unchanged
- [x] A saved settings record without the new key loads with the default
- [x] Verified in a real browser: the Player and squares show through a plate, the nearer of two overlapping Words reads over the farther, and the brackets clear the Focused Word

## Comments

Code: `Game.Layout.wordOffset`, `Game.Scene.wordNodes`, `Game.Settings` (`wordPlateOpacity`). Each broken rule below was applied on its own, `common-test` was run and went red, and the file was restored.

Criterion to mechanism (`common/test/`):

- 1.25 below, brackets above the text: `wordOffset` 1.25. The brackets' lower ends are 0.75 below the Enemy's centre (only the gap animates) and the text's top is 0.8 below it. Tests: "the Word is centred, 1.25 below the Enemy centre ..." (`SceneTests`) and "the brackets end above the top of the Focused Word's text at every moment of the snap-in and pulse" (`CursorTests`, every 10 ms over the snap and one period). Both red at an offset of 1.0, and at 1.2, where the two edges are level.
- The setting: a `real` field in the Colours group, so the page, the codec, the clamp and "Reset Colours" come from the field table. Tests: "the Word plate opacity setting: a Colours number, default 0.5, range 0 to 1", "a stored wordPlateOpacity is read, and clamped to 0 to 1", "reset Camera, Animation, Timing, Colours" and the count (26 numbers, 14 colours). Red with a default of 0.6, with a maximum of 2, and with the field left out of the table.
- Plate and letters: the plate is `backgroundColour` with the setting as its alpha; letters are unchanged. Tests: "a backing plate precedes each Word ... at half opacity ...", "the plate follows the background colour setting", "the plate's alpha is the wordPlateOpacity setting; its size, place and the Draw Order do not change" (0, 0.2, 1) and "the letters stay fully opaque whatever the plate opacity ...". The plate tests were red with an opaque plate, the letters test with letters at the plate's opacity. The existing Draw Order and plate size tests pass unchanged. The renderer needed no change: it already blends straight alpha as premultiplied.
- A record without the key: no new settings version, a missing key takes the default. Test: "a saved record without wordPlateOpacity loads with the default, keeping the rest" (and the version 1 record of ticket 07 still loads as the defaults). Red with a missing key read as 0.
- Browser: below.

"A plate never covers its own Enemy's square" still passes but has more slack at the new offset: it now fails only for a vertical padding above 0.3.

**Browser verification** (headless Chrome 1200x800 over CDP against the built backend, device scale factor 3 for the game, default view and Cursor settings; faster spawn and speed seeded and the `requestAnimationFrame` clock set by hand):

- Settings: a version 2 record without the key was stored with 0.5 after loading. The Colours group shows "Word plate opacity" 0.5, minimum 0, maximum 1. A typed 0.25 survived a reload, 7 clamped to 1, and "Reset Colours" gave 0.5.
- Cursor: Words koj, taf, hod, luf and bas (j, f, b, d, h, k, l, t), each at 0, 40, 80, 150, 350 and 750 ms after Focus and in Lock. No glyph touches a bracket. Pixel rows: the brackets and the square end at most 0.75 below the Enemy's centre; the tallest glyphs start about 0.86 to 0.87 below it (t about 0.91), a gap of at least 0.11 units, about 3.5 CSS pixels at this window height. During the snap-in the lower arms pass over the end letters with the same gap.
- Plates: with one Enemy parked above the Player, the Player shows through the plate (sampled 130,131,134, the expected half-way colour; 199,199,201 with the setting at 0.2) and the letters are fully bright. A square shows through another Enemy's plate. Of two overlapping Words the nearer is whole and bright, the farther dimmed where the nearer plate covers it.
- No page errors.

**Seen, left as specified.**

- Where letters of two Words overlap, the farther ones now show dimmed behind the nearer ones. In a pile of about 40 parked Enemies, many half-bright letters show between the near Words, and stacked plates darken what is under them (k plates let through 0.5 to the power k).
- White letters over the plated white Player have less contrast than over the background. They were readable.
- The Cursor is above every Word, so it can still cross another Enemy's Word.
