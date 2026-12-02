# 12: HUD layout and Stage progress

**What to build:** Today's HUD moves to its new places, and a strip at the top shows how far the current Stage has got. Layout D of the HUD prototype named in the spec is the reference.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 16)

**Blocked by:** 07 (Pixel text and the 35-unit view), 10 (Eighteen paced Stages)

**Status:** done

- [x] Points are large at the top left; Lives are under the Player, empty ones outlined; the Streak Meter is ten squares above the Player showing the share filled, whatever the group size, with the Bonus beside it; the Streak is at the bottom centre
- [x] The top centre shows the Stage number in its colour and a segment per Wave, each lighting as reached; the Menu control stays usable beside it
- [x] The "Esc: menu" hint is gone
- [x] Nothing overlaps at narrow and wide window sizes
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-02, from the build.

### Settings

None added or changed (no ranges or sentences to review). The HUD's places and sizes are fixed in code (`Game.Layout`), like the other art sizes spec section 17 lists.

### Where things are now

- **Top-left:** "Points" (1 high) over the Points Counter (2 high). If the number would run into the Stage line it is drawn 1 high; 7 digits fit even a window of aspect 1 to 2 (about 420 x 820), more would overlap the Stage line (not handled).
- **Top-centre:** "Stage N" in the Stage's colour and under it three segments, one per Wave, lit from the first up to the Wave reached (`Game.State.Stage.waveReached`; a breather counts as the Wave before it, and all three light once the Stage's length is over). The marks for Mini-bosses and the Boss are the later tickets' (13, 15).
- **Menu control:** stays a DOM button (ticket 16 moves it to the canvas), now right of the Stage line (2.6 HUD units right of the centre), the local build's Settings button under it. `app.css` sizes the buttons in HUD units (window height over 26) so the HUD never runs under them; in a narrow window the text shrinks (at most 5% of the width) so "Settings" stays on screen.
- **With the Player (the world's group):** the Streak Meter is ten squares (0.3, 0.1 apart) 1.6 above, lit from the left by the share filled, the last one partly while the share is between two (so the growth, flash and emptying animations of ticket 22 still run smoothly); the "+N" label sits right of them (it is 1 high; it was 0.8 high before ticket 07 made the font one size). The Lives are 0.5 squares, 0.25 apart, centred 1.3 below the Player, an outline of four 1/16 bars for a lost one.
- **Bottom-centre:** "Streak N", as before. The "Esc: menu" hint and `hintTextHeight` are gone (Escape still leaves).

### Decisions and judgement calls (the owner may want to overrule)

1. **Hit flash.** The flash was already the last overlay node, so it covers the HUD; no test pinned that (a gap that was there before). Closed here: a `SceneTests` case needs it to be the last overlay node, after every HUD node, and to be absent without a Hit (red under the HUD turns it red).
2. **Menu beside the Stage line, on its right.** Spec says "beside it"; the left was taken by the Points, and with the Menu on the right even a 420 px wide window shows Points, Stage line and Menu without overlap. The Menu control's place is modelled in the test as 3.5 HUD units wide (the Settings button, local build only, is wider than Menu: about 4.3 units, and sits under it).
3. **Points block:** "Points" label above the large number, not beside it, so the block stays 3 units wide (a label beside a 5-digit number would not fit a narrow window).
4. **Streak Meter share:** the squares are rounded to a part-lit square, not a whole one, so a group of 4 at Streak 3 lights 7 whole squares and half of the eighth.
5. **Lives marks** do not wrap: 1000 Lives are still one very wide row (open item 4 of the handover).
6. **Words and Enemies pass under the HUD** (the Menu button, the Stage line, the Points): the field is drawn under the HUD, as before. A Word under the Player's Lives hides them (Words draw over the Player's group); the Lives are legible only when no Word sits there. The spec puts the Lives under the Player, so I left it.

### Verification

- Gates: `tools/gates.sh t12 .#local`: common-test 711 cases (was 703, +8: the meter squares, partial square, Stage line and segments, `waveReached`, Points size, Hit flash order, no-overlap sweep, Lives outlines, Esc hint gone), renderer-test 39, no warnings in our modules; `tools/check-builds.sh` accepts the builds.
- Mutations: flash first in `sceneOverlay` fails the Hit flash test; Points always large fails the Points-size and no-overlap tests.
- Browser (headless Chrome against the exported built pages, `.#local` and `.#haskell-nix`): screenshots at 1280 x 720 (1x and 2x), 1920 x 600, 600 x 400 and 420 x 820 (1x and 2x), looked at (not saved in the repo; 1000 x 860 not taken); the Menu control at 420 x 820 is the element on top at its centre and a real mouse click on it goes to the Start page; no console errors.

### Review, 2026-12-02

Criteria checked against the tests and mutations in the report; gates ran once (common-test 711, renderer-test 39, no warnings in our modules, check-builds passes). The Hit flash order gap is closed by a SceneTests case. For the owner: Menu sits right of the Stage line; Points over 7 digits at about 420 px wide would run into the Stage line (not handled); Lives do not wrap; no 1000x860 screenshot, and the screenshots are not in the repo. Closing commit: Lay out the HUD: Points top left, Stage line with Wave segments, Lives and Streak Meter at the Player.
