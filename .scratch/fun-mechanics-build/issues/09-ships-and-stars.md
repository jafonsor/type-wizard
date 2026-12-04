# 09: Ships and stars

**What to build:** The field looks like space: the Player and Enemies are pixel ships over still stars, and the Shot, Plus Signs, Cursor and Streak Meter are drawn in the same pixels. Look D of the Space theme prototype named in the spec is the reference.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15)

**Blocked by:** 08 (Owner check: text and zoom)

**Status:** done

- [x] The Player is a white ship with a blue engine that eases round to face its Focus; an Enemy is a dart in its Stage's colour pointing at the Player
- [x] Each ship shape is made at start-up as images for 64 directions and tinted with its colour
- [x] Sparse still stars, fixed in the world in one layer, replace the dot grid; the dot grid colour setting becomes the star colour
- [x] Shot, Plus Signs, Cursor, Streak Meter and Lives are drawn in field pixels; the Shot duration defaults to 0.3 s
- [x] A destroyed Enemy breaks into pieces for 0.7 s
- [x] Motion is calm: nothing spins, and stars and engine flames are still
- [x] The Hit flash, the Grace Period blink, the Shot colour ramp, the Streak Meter animations and the Cursor colours work as before
- [x] Frame time with a crowded field is measured and recorded under Comments
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

- **Star colour** (`starColour`, Colours group; it is the old `dotGridColour` renamed, so a stored `dotGridColour` is ignored). Range: any `#rrggbb`. Default `#2a3140` (the dot grid's, "today's" per spec section 17). Description: "The colour of the still stars on the background."
- **Shot duration** (`shotDuration`, Animation group): default now **0.3** s (was 0.12). Range unchanged, 0 to 60. Description now: "How long the Shot takes to reach a killed Enemy, whose ship stays on screen until then."
- Player colour description now says "ship". No other setting was added or changed. Art sizes, the engine colour (`#4aa3ff`), the turn time (0.3 s), the star cell and the pieces (6, 3 pixels, 0.7 s) are fixed in code (`Game.Layout`, `renderer.js`).

### Decisions and questions for the owner

1. **Star colour default.** The spec says today's colours stay with the star colour taking the dot grid's place, so it stays `#2a3140`. On the `#0e1117` background that makes dim stars (alpha 0.45 to 1 of it); the prototype used `#9fb4d8` at 18 to 48%. Seen in the browser they read as faint specks, still visible. A lighter default is the owner's call.
2. **Meter track colour** is the same grey as the star default but fixed in code (it never followed the dot grid setting); I kept that.
3. **Ship sizes.** The prototype's hull is about 1.05 from its centre and the dart about 1.0; I scaled them (hull 0.9, dart 0.7 of the prototype) so the Lives and Streak Meter stay clear of the Player and the dart stays inside the Cursor's brackets and above its Word. The look is therefore a little smaller than look D.
4. **Pixel sizes of the old parts** were made whole game pixels: Streak Meter squares 0.3 to 0.3125 and gap 0.1 to 0.125 (so the meter and its "+N" label are a little wider), Plus Sign bars 0.1 to 0.125 thick, Cursor parts 0.1 to 0.125. Positions are not snapped.
5. **Heading.** The ship turns only when a different Enemy gets Focus (0.3 s, quadratic ease-out, the shorter way round) and keeps its heading when Focus ends; with no Focus yet it faces up. The spec says only "easing round to face its Focus", so what it does without a Focus is my choice.
6. **Piece spread.** The six pieces start 0.3 from the Enemy's place, travel 0.9 further and fade from alpha 0.8; their angles are fixed by the Enemy's x position (no randomness, nothing spins). Not given by the spec.
7. `Triangle` (renderer) is no longer used by the game; I left the primitive in.
8. The `Shot` sprite is small (0.5 by 0.3 as today) and is drawn under the Lives for its first moments; `shotLength` and `shotWidth` in `Game.Layout` are now documentation only (the shape is in `renderer.js`).

### Frame time

Headless Chrome (SwiftShader software GL, 1280 x 720, 1x), built local page, `?bench`: mean time in the per-frame Haskell callback (pull, flatten, pack and the draw call) over 6 s of steady play.

- Ordinary Round, about 5 Enemies: 1.9 ms per frame (JS side of the draw 0.04 ms).
- Crowded: 49 Enemies in the state (a 50-Life run with `stage1Pace` 1500 and slow Enemies, so many sit just off screen): 5.5 ms per frame (draw 0.04 ms). Each Enemy costs a dart and a Word plate and text, plus about 150 star squares for the whole view.
- I did not measure the build before this ticket, so I cannot give the change; on this machine the crowded field is a third of a 60 Hz frame.

### Verification

- Gates: `tools/gates.sh t09 .#local` (run before the one-sentence edit of the star colour's description, which `tools/check.sh --test` re-ran green afterwards): common-test 723 cases (was 711, +12), renderer-test 37 (was 39: eight dot grid cases went, six sprite cases came), no warnings in our modules; `tools/check-builds.sh` accepts the builds.
- Browser (headless Chrome against the exported built pages, local and deployed): looked at 1280 x 720 at 1x and 2x: white ship with the blue engine over still stars; the ship faces the Focused Enemy (tested Focus below and to the right: the hull points down-right with the engine on the far side) and eases there; darts in the Stage colour all point at the Player, in many different directions; a destroyed Enemy leaves six small squares fading over about 0.7 s and then Plus Signs; the Shot seen mid-flight with `shotDuration` 3 and the dying dart without its Word under it; the Hit flash and Grace blink were not looked at again (their tests pass; the code is unchanged apart from the Player's alpha now sitting on both ship images). No console errors, no frame errors. Not checked: the 64 directions one by one (the pixel art of a few was looked at), the tint of Stages other than the first (tests pin the colour mapping), a Hit in the browser.

### Review, 2026-12-03

Criteria checked against the tests and browser notes in the report; gates ran once (common-test 723, renderer-test 37 after 8 dot-grid cases went and 6 sprite cases came, no warnings in our modules, check-builds passes). One star-colour description string changed after the gates and was only re-checked natively (`tools/check.sh --test`); the final gates run on the branch covers it. For the owner: star colour kept at `#2a3140` (faint; the prototype's was lighter); ship sizes scaled 0.9 and 0.7 from look D; the ship's turn time (0.3 s) and its keeping the heading when Focus ends are the agent's choices; frame time was not compared with the build before this ticket. Closing commit: Draw the field as space: pixel ships over still stars, Shot, pieces and meter in field pixels.
