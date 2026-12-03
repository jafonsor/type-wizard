# 17: Winning screen and Round Summary

**What to build:** The rest of a Round's screens move to the canvas: winning, the Round Summary and the paused notice.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 3, 16)

**Blocked by:** 16 (Typed menus: start page and Break)

**Status:** done

- [x] The winning screen opens 1 s after the final Boss dies: "Round won", the ship ringed by 18 darts, and `summary`
- [x] The Round Summary shows the Stages passed, how the Round ended, the Furthest Stage, Points, words per minute, Accuracy, Kills, Longest Streak and Streak, with `again` and `start`
- [x] Enter no longer plays again; Escape on either screen leaves to the start page
- [x] The paused notice is drawn on the canvas and behaves as before
- [x] Of the web page elements, only the local Settings page, its panel and button, and the "cannot be drawn" error remain
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

None added or changed (no ranges or sentences to review). The places, sizes and words of the two screens and the paused notice are fixed in code (`Game.Menu`, `Game.Scene.Menu`), like the other art sizes spec section 17 lists.

### Where things are now

- **What an ended Round shows** is a new state field, `overScreen`: after a win `WinWait t` (`t` is the `lastTime` of the winning Kill or of the Tick that found the field empty), then `WinningScreen` once an Over Tick is `breakDelay` (1 s, the same constant as before a Break) past `t`; after a loss `SummaryScreen` at once (no winning screen, no wait). During the wait the field stands as it was with its HUD and the Menu control; typing does nothing (`menuKind` is `Nothing`).
- **Winning screen** (`WinningMenu`): "Round won" in gold at y = 7 (menu units, as the start page's), the ship ringed by 18 `Dart` sprites at 3.6 units from it (1.1 units big, one per Stage in its Stage colour, Stage 1 at the top and going counter-clockwise, each pointing at the ship), the word `summary` at y = -6.5 and the hint "Type summary to see how the Round went". `summary` turns the ship to it like every menu word and opens the Round Summary.
- **Round Summary** (`SummaryMenu`), top to bottom: the 18 Stages in a line (those passed in their Stage colours, the rest dim), how the Round ended ("Round won" in gold or "Lost in Stage N" in red, large), the Furthest Stage ("Furthest Stage: N", or "Won" in gold once any Round was won; nothing before the first Round), the ship with `again` 6 units left of it and `start` 6 right, then six lines under it (Points, Words per minute, Accuracy, Kills, Longest Streak, Streak, 1.3 apart) and the hint "Type again to play another Round, or start". `again` is a request for the page, as `play` is (`PlayAgain`, a new `MenuAction`; the page starts the Round a propagation later); `start` leaves for the start page in the state (`ToStart`, `leaveToStart`).
- **Enter** does nothing on both screens (the page no longer plays again on it), and Escape leaves from both. The key shim still reports `Enter`; it only wakes a paused Round.
- **No HUD, no Menu control, no meter and no Lives** are drawn on the two screens (`hudShown`, `Game.State.Menus`); the Menu control cannot be pressed there.
- **Paused notice**: drawn by `Game.Scene.Menu.pausedNodes` in the overlay (under the Hit flash): a full-screen square of the background colour at 75% (the old CSS's rgba(14, 17, 23, 0.75)) and "Paused, click or press any key to resume" in the middle, 1.4 units high, scaled down to fit a narrow window. Shown while `paused` and the settings panel is closed, as the DOM element was; what resumes the Round is unchanged.
- **Web page elements left**: the local Settings page, its panel and button and the "game cannot be drawn" error. `Frontend.Game` lost the Summary panel, the buttons, the paused overlay and the Enter-to-play wiring; `app.css` lost `.round-summary` and `.paused-overlay`; `?hook` gained `overScreen`.
- **Removed**: the `Leave` input ("Back to start" was its only sender); `start` and Escape are the state's own. `Game.Summary.summaryRows` no longer holds the "Result" row (`endedText` and `stagesPassed` say how it ended); its labels are "Words per minute" (was "WPM").
- **An Over Tick now moves `lastTime`** (the ship's turns on the menus and the winning screen's second need a clock; ticket 16 did the same for `Idle`). The tests that pinned "an Over Tick does not move `lastTime`" now pin that it does, and that records still expire.

### Decisions and questions for the owner

1. **Stages passed** is `resStage - 1` for a lost Round (all 18 when won). With the local Starting Stage 5 a Round lost in Stage 7 reports 6 passed, the skipped Stages included.
2. **Escape from the winning screen** leaves for the start page (spec: "leaves to the start page from the winning screen and Round Summary"); it does not go to the Summary first.
3. **Rows kept out because later tickets own them**: Bolts earned, the active Upgrades with their ranks and the `hangar` word (tickets of the Bolts and the Hangar). The six statistics are the ones that exist.
4. **Layout is the agent's**: the rows' places above, a single column of statistics (not two), the title colours (gold when won, red when lost), the dart size and radius, the notice's size.
5. **The local build's Settings button overlaps** the top of the start page's Furthest Stage line (as before this ticket); the Summary's title and Furthest Stage line sit below it on purpose (y = 7.6 and 6, first drawn at 9 and moved after the browser check showed the overlap). The winning screen's title is clear of it.
6. **The Round's own HUD is gone behind the Summary** (it was a DOM panel over the frozen canvas before): the Points are said once, on the Summary.
7. **While paused (a blurred window) the Summary is not affected**: nothing pauses in `Over`.

### Verification

- Tests: `tools/check.sh --test`: common-test 887 cases (was 873, +14: `MenuTests`' "winning screen and Round Summary" and "paused notice"; the Round-end rows of `AnimationTests`, `HitTests`, `FeedbackTests`, `TypingTests`, `LiveSettingsTests`, `StageTests`, `BossTests` and `MenuTests` changed to the new rules), renderer-test 37.
- Mutation checks (`tools/mutate.sh`, 16 mutants, one batch; M9 did not build the first time and was re-run alone): M1 the winning screen opens at once (KILLED), M2 a lost Round waits for a winning screen (KILLED), M3 17 darts (KILLED), M4 every dart in Stage 1's colour (KILLED), M5 `summary` leaves (KILLED), M6 `again` leaves (KILLED), M7 Kills and Longest Streak swapped (KILLED), M8 the Stage lost in counts as passed (KILLED), M9 no Furthest Stage line (KILLED after the fix of the mutant), M10 Enter acts on the Summary (KILLED), M11 Escape does nothing on the two screens (KILLED), M12 the notice shows with the panel open (KILLED), M13 the notice is never drawn (KILLED), M14 the Menu control is live behind the Summary (KILLED), M15 an Over Tick does not move the time on (KILLED), M16 typing is taken in the second before the winning screen (KILLED).
- Browser (headless Chrome, 1280 x 720, 1x; scripts `.scratch/fun-mechanics-build/issues/17-browser/drive.mjs` and `win.mjs`; screenshots looked at, kept in the scratchpad, not in the repo):
  - the deployed variant of `ob-run`: a Round with no typing until it was lost: the paused notice (a `blur` event; one key resumed and was swallowed; no DOM `.paused-overlay`), then the Round Summary at once ("Lost in Stage 1", the six lines, `again` and `start`, the ship facing the word typed), Enter did nothing, `ag` green then a wrong letter red, Tab dropped the word, typing `again` started a new Round, a click on `start` after the second loss went to the start page; no `.round-summary` in the DOM; no console errors.
  - the winning screen could not be reached in the deployed build (no Starting Stage), so the local build from the gates (`result-1`) was exported and served: with `{"startingStage":18,"startingLives":99,"stage18Length":8,"stage18Pace":20,"stage18Minis":0,"stage18Extra":0,"stage18Boss":4,"stage18Speed":3}` the Boss was typed down (a script reading the hook): `winWait` for the first 0.3 s with the field and HUD on show, `winning` by 1.7 s (the title, the ring of 18 darts in their six colours, `summary`), Enter did nothing, `su` typed, `summary` opened the Summary ("Round won" gold, 18 coloured cells, "Furthest Stage: Won", the statistics), Escape went to the start page, `localStorage` holds `furthestStage` 18 and `won` true. No console errors (a first run, before the Summary's rows moved down, logged one `Failed to fetch` from `ghcjs/all.js` in the page served by Python's `http.server`; it did not come back). The script is `.scratch/fun-mechanics-build/issues/17-browser/win.mjs`.
  - Not driven: Escape from the winning screen and a click on `summary` (tests only), the Summary at other window sizes (the "inside the window" test covers aspects 0.5 to 16:9), the paused notice in the local build with the panel open (tests only).

### Review, 2026-12-03

Criteria checked against the tests, the 16 mutants (all killed; M9 needed a fix to compile first) and the browser notes (winning screen driven on the local build with Starting Stage 18); gates ran (common-test 887, renderer-test 37, no warnings in our modules, check-builds passes). Open for the owner: layout, title colours, dart size and hint lines are the agent's; "Stages passed" is the Stage lost in minus 1, so a Starting Stage shortcut counts skipped Stages; Escape from the winning screen goes to the start page, not the Summary; Bolts earned, active Upgrades and `hangar` are left to tickets 18 to 21; the local build's DOM Settings button overlaps the start page's Furthest Stage line. Closing commit: Add the winning screen and the Round Summary on the canvas.
