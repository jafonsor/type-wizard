# 07: Pixel text and the 35-unit view

**What to build:** Every Word and HUD line is drawn in the bitmap font as pixel text, on a view 35 units high, with pixel edges blended so pixels look even on any screen.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15; ADR 0008)

**Blocked by:** 02 (Smaller state and scene modules), 04 (Settings in a local build only)

**Status:** done

- [x] Text is the Spleen 8x16 bitmap font, with its licence shipped; a field letter is 0.5 units wide and 1 tall
- [x] The view height defaults to 35 units and stays a setting
- [x] A field game pixel is 0.0625 units and may cover a fractional number of screen pixels, its edges blended over one screen pixel; everything scales with the window
- [x] The HUD uses the fixed pixel of a 26-unit view (416 game pixels from top to bottom), whatever the view setting
- [x] Spawning, Visible Words and the Camera follow the size of the drawn text
- [x] Words move smoothly in screen pixels
- [x] Screenshots on a 1x and a 2x screen at a few window sizes are recorded under Comments, ready for ticket 08
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

### Screenshots for ticket 08 (owner check)

Taken from the built pages (`.#local` for most, `.#haskell-nix` for two), in headless Chrome 1x and 2x (`deviceScaleFactor`), SwiftShader WebGL, driven by `07-screenshots/shoot.mjs` (a CDP script: sets the window size and ratio, opens the page with `?hook`, presses Play, waits, types the first two letters of the closest Word so one Word shows the typed colour, takes a PNG). The local runs used stored settings for a calmer Round (`intervalStart` and `intervalEnd` 1.2, `enemySpeed` 1.5, `startingLives` 5); Enemies were not killed, so they pile up round the Player and the red Hit flash shows in the 2x runs. All in `.scratch/fun-mechanics-build/issues/07-screenshots/`:

| File | Window (CSS px) | Ratio | Field letter width | Note |
|---|---|---|---|---|
| `local-1280x720@1x.png` | 1280 x 720 | 1x | 10.3 px | |
| `local-1280x720@2x.png` | 1280 x 720 | 2x | 10.3 CSS px (20.6 device px) | |
| `local-1000x860@1x.png` | 1000 x 860 | 1x | 12.3 px | the 860 px tall window ticket 08 names |
| `local-1000x860@2x.png` | 1000 x 860 | 2x | 12.3 CSS px | red flash from a Hit |
| `local-600x400@1x.png` | 600 x 400 | 1x | 5.7 px | small window, no minimum size |
| `local-600x400@2x.png` | 600 x 400 | 2x | 5.7 CSS px | |
| `local-420x820@2x.png` | 420 x 820 | 2x | 11.7 CSS px | narrow, phone-like |
| `deployed-1280x720@1x.png`, `deployed-1280x720@2x.png` | 1280 x 720 | 1x, 2x | 10.3 px | deployed build, default settings |
| `crop-field-text-1x-zoom.png` | | 1x | | the Word "moo" (first two letters typed) from `local-1000x860@1x.png`, cropped and enlarged 7x with nearest-neighbour, to see the blended pixel edges |

Letter width on screen is 0.5 units times (window height / 35). What I saw: Words read clearly at 860 px tall (about 12 px a letter) and at 720; at 400 px tall (6 px a letter) they are small but still legible on the 1x screen; the 2x screens are crisp with soft, even edges and no uneven pixel columns; the HUD text and Lives are visibly chunkier than the field's (its own 26-unit pixel). The owner's own screens are what ticket 08 decides on, since I could not judge them.

Seen while checking, for the owner and ticket 12 (the HUD layout is ticket 12's):

- In a narrow window (`local-420x820@2x.png`) the HUD's "Esc: menu" and "Streak N" overlap, and "Points N" runs under the Settings button of the local build. The HUD text is now 16 HUD pixels tall (1 unit of 26 high view) where it was 0.8 and 0.6 units, so less width is left.
- The DOM Menu and Settings buttons are unchanged (ticket 16 moves them to the canvas).

### Settings

Only one setting changed:

| Setting | Default | Range | Description |
|---|---|---|---|
| World height (units), `worldHeight` | 35 (was 26) | 4 to 200 (unchanged) | How many units the field shows from top to bottom (the HUD keeps its size); higher zooms out and makes Words smaller. |

No setting was added. The HUD's 26 units is fixed in code (`Game.Layout.hudViewHeight`), like the other sizes spec section 17 calls fixed.

### Decisions and judgement calls

- A Word is now centred 1.3 below its Enemy (was 1.25). The rule in `Game.Layout` is that the top of the text stays below the lower ends of the Cursor's brackets (`wordOffset` less half the text height is more than half `cursorBarHeight`); with a text 1 high, 1.25 would leave them level (0.75 against 0.75), so I kept the old gap of 0.05 (1.3 - 0.5 = 0.8 against 0.75). The plate's padding stays 0.1 and 0.05.
- The HUD text, the "Esc: menu" hint and the "+N" Bonus label are all 1 unit tall (16 pixels of the font) because the font has one size; the hint was 0.6 and the HUD lines 0.8, the label 0.8. The hint is told apart by its muted colour only. If the owner wants a smaller hint, it needs half-size text (8 by 16 font pixels cannot be halved cleanly), so I did not.
- Lives squares, the Streak Meter, the Player and Enemy squares, margins and the dot grid keep today's sizes. The Streak Meter and the Lives are "drawn with the field" in spec section 15 (the Lives row is drawn with the overlay today and stays so until ticket 12 lays out the HUD); art sizes belong to tickets 09 and 12.
- The Hit flash is an overlay node, so it covers the overlay's 26-unit view.
- Spawn places (and so every pinned place in `StateTests`' determinism group) moved with the larger view and the bigger text; the recorded ticks, Words, Stages and angles are unchanged, the places were re-recorded after checking that the spawn-place property tests (the square and Word wholly outside the slide window, touching it, nothing nearer) pass.
- `LiveSettingsTests` pins the view at 26 units for its Camera slide rows (`wide`), so that the Enemy is still cut by the edge; they tested the setting's effects, not the default.
- README numbers I could not re-measure and marked as such: the narrow-view limits under "Visible Words" and the margin figures under "Held target" were measured with the old text and 26-unit view. The spawn paragraph's figures (distances, 1.75 to 3.7 s) were recomputed.

### Verification

- Gates: `tools/gates.sh t07 .#local` (builds `.#haskell-nix`, `.#local`, `common-test`, `renderer-test`, searches `nix log` of every one of our derivations for `\.hs:[0-9]+:[0-9]+.*warning`): common-test 666 cases (was 662), renderer-test 39 (was 36), 0 failures, no warnings; `tools/check-builds.sh` accepts the two builds.
- Browser: the built deployed and local pages in headless Chrome (above): no console errors, `TypeWizardRenderer.stats.errors` 0, canvas backing store is the CSS size times the ratio at 1x and 2x, Words, Lives, Points, Streak, Esc hint and Cursor all drawn in Spleen.
- Not verified: a real GPU (SwiftShader only), a real 2x display or a real browser window drag between screens, Safari and Firefox, the owner's own screens.

### Review, 2026-12-02

Diff read against each criterion; gates ran once (common-test 666, renderer-test 39, no warnings in our modules, check-builds passes). Open for the owner in ticket 08: `wordOffset` 1.25 to 1.3 (keeps the 0.05 gap above the Cursor brackets), HUD hint and "+N" label now share the one font size, narrow-window HUD overlap (ticket 12). Closing commit: see git log (Draw text in the Spleen bitmap font on a 35-unit view with blended pixel edges).
