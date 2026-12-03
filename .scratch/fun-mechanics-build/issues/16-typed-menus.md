# 16: Typed menus: start page and Break

**What to build:** The start page and the Break are pixel art on the game's canvas, moved through by typing words or clicking them.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15, 16)

**Blocked by:** 11 (Extra Enemies and Furthest Stage), 14 (Capitals), 15 (Bosses and Breaks)

**Status:** done

- [x] The menu rules of spec section 16 hold: distinct first characters, the ship turning to the word, a hint line, wrong letters in red, Tab dropping a word, Enter doing nothing, clicks doing what typing does
- [x] Menu typing counts towards no Streak, Bonus, words per minute or Accuracy, and its Typos cost nothing
- [x] The start page shows the 18 Stages with the Furthest Stage (gold once won), the title, Streak, Bonus and "Reset progress" (two clicks), with the words `play` and, in the local build only, `settings`
- [x] A Break offers `next`, which starts the next Stage
- [x] Escape does nothing on the start page and abandons the Round in a Break
- [x] The Menu control is drawn on the canvas, and the `Words: N` line is gone
- [x] The menu pixel shrinks only when a narrow window cannot fit a menu's width
- [x] "CAPS LOCK IS ON" shows on menus
- [x] The local Settings page stays an ordinary web page
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

None added or changed (no ranges or sentences to review). The menus' places, sizes and words are fixed in code (`Game.Menu`, `Game.Layout`), like the other art sizes spec section 17 lists.

### Where things are now

- **One Game page.** The page switch has `Game` (the canvas: start page, Round, Break) and, in the local build, `Settings`. The old `Start` page and its `data-page="start"` are gone; going back to the start page keeps the canvas and its renderer (the state is `Idle` again, `leaveToStart`). The Menu DOM button is gone, replaced by a drawn control; the local Settings button stays DOM and sits under it.
- **Start page**, laid out in HUD units (origin the middle, +y up): the 18 Stage cells at y = 11.2 (0.7 wide, 0.25 apart), the Furthest Stage line under them, "TYPE" and "WIZARD" at 2.5 units left and right of the ship (text 2 high), `play` (and `settings` in the local build, 5 units either side; `play` alone at the middle in the deployed one) at y = -4.5, "Streak N   Bonus N" at -7, the "Reset progress" frame at -9.2, the capitals line at -10.8 and the hint line at -12. Menu width 18 units.
- **Break**: "Stage N cleared" (2 high, Stage colour) at y = 5, the hint at 3, `next` at (0, -5), over the HUD. Menu width 17 units.
- **Words.** `next`, `play`, `settings` are lowercase, as spec section 16 lists them; the first letters differ (`p`, `s`, `n`; a test pins that no menu repeats a first character, case counted).

### Decisions and questions for the owner

1. **Wrong letters lock the word, as in the field.** A wrong letter shows the expected letter in the Lock colour and nothing moves until it is typed; the spec says only "a wrong letter shows red". The alternative (the wrong letter flashes red and the word carries on) was not built.
2. **The Furthest Stage on the start page.** The spec says "the 18 Stages in a line with the Furthest Stage (gold once won, absent before the first Round)". Built as 18 cells (the Stages up to the Furthest in their Stage colours, the rest dim) and the line "Furthest Stage: N" under them; once any Round was won every cell and the line are gold ("Furthest Stage: Won"); before the first Round the cells are all dim and there is no line. Also: no Stage numbers on the cells.
3. **The title is split round the ship** ("TYPE", ship, "WIZARD"): the spec says "the title around the ship".
4. **Reset progress stays armed** after its first press until the second one (today's behaviour: nothing disarms it). The armed flag lives in the state, so leaving the page loses it.
5. **Escape in play still leaves** for the start page (today's behaviour, spec 16 does not list it); in a Break and on the Round Summary it does the same; nothing on the start page; nothing while the settings panel is open.
6. **Enter does nothing in a Break** now (the stand-in of ticket 15 is gone), and nothing on the start page. It still plays again from the Round Summary (ticket 17 replaces that) and wakes a paused Round.
7. **A press is acted on at `mousedown`**, as the pause's resume was. A press while the Round is paused only resumes it (also on the Menu control).
8. **No WebGL means no menu.** The start page is on the canvas, so where the renderer cannot start only the error shows, and in the local build the Settings page cannot be reached (it was a DOM button on the start page). Not handled; say if a DOM fallback is wanted.
9. **The local Settings button also shows on the start page** (it opens the panel there too; nothing is paused as no Round is in play). The panel needs the canvas page, so it could not be left out without a change in `Frontend.Page`; the owner may prefer it hidden there.
10. **Page and state talk one propagation apart.** The request of the `play` word (a Round starts), and the app's `Save` reaching the state for the start page, go through `delay 0`: made in the same propagation they are a causality loop (the Save changes because of the state). So `Start` comes a moment after the word is finished, and the start page shows a changed Save a frame late.
11. **Caps Lock on menus** is the plain "CAPS LOCK IS ON" line (above the hint line on the start page, the HUD's line in a Break); "HOLD SHIFT FOR CAPITALS" can only follow a press in play.
12. **A Tick in `Idle` now moves `lastTime`** (the ship's turn needs a clock); the test that said a Tick does nothing before `Start` says so now.
13. **`progressChanged` ignores a state that is `Idle`**, so leaving a Round never rewrites the save (the state made again has Stage 1 and no kills).
14. The text sizes of the menus (words 2 high, other lines 1 high) and the places above are the agent's choices.

### Verification

- Tests: `tools/check.sh --test`: common-test 873 cases (was 832, +41: `MenuTests` and the Break tests rewritten to type `next`), renderer-test 37. Test modules call `TestSupport.typeNext` where they pressed Enter to end a Break.
- Mutation checks (`tools/mutate.sh`, 21 mutants, one batch): all KILLED. M1 word matching ignores case; M2 the ship does not turn; M3 the Break's hint names the wrong Stage; M4 a wrong letter does not lock; M5 Tab does not drop; M6 Enter picks `play`; M7 a press does not turn the ship; M8 menu typing counts a correct Keystroke; M9 a locked menu word clears the Streak; M10 17 Stage cells; M11 a won Round is not gold; M12 `settings` in the deployed build; M13 `next` does not start the next Stage (it also hangs the Stage-climbing tests, which were stopped by hand); M14 Escape acts on the start page; M15 Escape in a Break does not abandon; M16 no Menu control drawn; M17 the menu drawn larger than the HUD pixel in a wide window; M18 Caps Lock line only in play; M19 Reset progress asks at once; M20 leaving counts as progress; M21 a press on the Menu control does not leave.
- Browser (the deployed variant of `ob-run`, headless Chrome, `.scratch/fun-mechanics-build/issues/16-browser/drive.mjs`; screenshots looked at, kept in the scratchpad, not in the repo): the start page at 1280 x 720, 600 x 400 and 420 x 820 (2x) (Escape and Enter do nothing, `pl` green with the ship turned to `play`, a wrong letter red, Tab drops it, Caps Lock line, Furthest Stage 7 with 7 lit cells, "Won" all gold, "Reset progress" armed then cleared by the second click and the saved Streak and Furthest Stage gone from `localStorage`); a click on `play` at 420 x 820 starts a Round; a click on the Menu control leaves it; typing `play` at 1280 x 720 starts one; a Stage 1 Round played to its Break: the Break message, hint and `next` drawn, `ne` typed with Accuracy, words per minute, the Streak and `roundTime` unchanged, `z` red, Tab dropped, Enter and a capital `N` did nothing, a click on `next` started Stage 2 with the Streak and Points carried, Escape in play went to the start page with the Streak kept (`localStorage` Streak 16, Furthest Stage 2). No console errors. Not driven: the local build and its panel, Escape in a Break (tests only), the winning Stage 18, a real Caps Lock key (the shim's `modifierCapsLock` was synthesised).

### Review, 2026-12-03

Criteria checked against the tests, the 21-mutant batch (all killed; M13 hung the Stage-climbing tests, which counts as red) and the browser notes; gates ran once (common-test 873, renderer-test 37, no warnings in our modules, check-builds passes). Open for the owner: the local build, its Settings page and Escape in a Break were not driven in a browser; without WebGL there is no menu and the local Settings page cannot be reached (the `settings` word is on the canvas); a wrong letter locks the word (the spec says only red); Escape in a Break or on the Summary leaves for the start page; menu widths, text places and the Menu control size are the agent's choices. Closing commit: Add typed menus: the start page and the Break are drawn on the canvas, moved through by typing or clicking words.
