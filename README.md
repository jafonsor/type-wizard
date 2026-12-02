# Type Wizard

A top-down typing game in Haskell compiled to wasm (reflex-dom, Obelisk v2). The plan is `.scratch/type-wizard/spec.md`; terms are in `GLOSSARY.md`.

## Layout

- `common`: shared code (`Common.Route`) and the pure game modules (`Game.Settings`, `Game.Build`, `Game.Save`, `Game.Words`, `Game.State`, `Game.Layout`, `Game.Scene`, `Game.Summary`, `Game.Debug`; `Game.Settings`, `Game.State` and `Game.Scene` have their parts behind them, see "Game modules" and "Settings and saved progress"), with a test-suite (`DefaultsTests` for the defaults file, the stored settings and the ranges, `BuildTests` for what each build keeps, `SaveTests` for the saved progress (shape, clamping, migration, a newer version, Reset), `WordsTests` for the Word choice, `StateTests` for spawning, `TypingTests` for the typing table, `ScoringTests`, `HitTests` for Hits, Lives, Round end (and that nothing is banked) and blur, `VisibilityTests` for which Words can take the Focus, `SceneTests`, `AnimationTests`, `CameraTests`, `CursorTests`, `FeedbackTests` for the Hit and Streak feedback, `LiveSettingsTests` for settings changed during a Round and the settings panel's pause). The scene builder imports the renderer's types, so `common` depends on `renderer`; `Game.State`, the modules behind it and `Game.Words` do not.
- `renderer`: the 2D renderer library (`Renderer` is the whole interface; `Renderer.Internal` is the pure layer, exposed for tests: its own, and a `common` test that pins the glyph advance), with a test-suite. Its JS executor is `static/src/js/renderer.js`, and the font its glyph atlas is made from is `static/src/js/spleen.js` (Spleen 8x16; its licence is `static/src/fonts/spleen-LICENSE`, which ships with the page).
- `common/defaults.json`: every setting's default, compiled into the game (see "Settings and saved progress").
- `frontend`: the browser app (`Frontend`, `Frontend.Page`, `Frontend.Game`, `Frontend.Storage`, `Frontend.Words`, `Frontend.Bench`, and in the local build `Frontend.Settings`). `frontend/wasm` and `frontend/js` are Obelisk wrapper packages that cross-compile it.
- `backend`: a stub that serves the page and its files. No game logic.
- `static/src`: static files (CSS) served as is. `static/generated` is Obelisk's generated package; cabal rewrites `static/generated/src/Obelisk/Generated/Static.hs`, so revert it, never commit changes to it.
- `config`: Obelisk config.
- `frontend/words/words.txt`: the embedded word list, generated from SCOWL (see "Word list" and `frontend/words/SOURCES.md`).
- `deps/obelisk`: git submodule (fork `jafonsor/obelisk`, same commit as `type-solution`). `deps/nix-haskell`, `deps/nixpkgs` and `deps/reflex-dom` are symlinks into it.

### Game modules

`Game.State` is the interface of the rules and `Game.Scene` that of the scene builder; the rest of the game, the tests and the page import those two. What is behind them is in the cabal file's `other-modules`. Each module's header holds its rules.

| Module | Holds |
|---|---|
| `Game.State` | the inputs, `step`, the settings in force, the order inside a Tick, blur and the settings panel, the expiry of the animation records, and when the Camera and Cursor records change |
| `Game.State.Core` | the `GameState` record, its start, and the questions several rules ask (the Focused Enemy, distances, the Camera's centre now) |
| `Game.State.Spawn` | when and where an Enemy appears, its Word and the Stage counters |
| `Game.State.Typing` | what a letter does, and which Words are Visible |
| `Game.State.Score` | what a Kill and a Typo do, the Streak, the Bonus, Accuracy and words per minute |
| `Game.State.Hits` | Hits, Lives, the Grace Period, the blink and the red flash |
| `Game.State.Round` | how a Round starts and ends (nothing is banked) |
| `Game.Enemy` | an Enemy (and `Vec2`) and how it moves |
| `Game.Camera` | the Camera record and where the Camera should rest |
| `Game.Cursor` | the Cursor record |
| `Game.KillAnim` | the Shot and Plus Sign record |
| `Game.Meter` | the Streak Meter's animation record |
| `Game.Scene` | `buildScene`: the Camera, the world, the overlay and the Hit flash |
| `Game.Scene.World` | what the Camera moves over: background, dot grid, Player, Streak Meter, Enemies, Words, Cursor, Shots and Plus Signs |
| `Game.Scene.Hud` | the screen-fixed HUD: Lives, Points and the Points Counter, Streak, the Esc hint |
| `Game.Scene.Paint` | the colours (settings, Stage, Shot ramp) and node placing the others share |

The animation records are start-time records: made by the step, evaluated by the scene builder at the frame time. Among the rules, imports go one way only: `Core` uses `Game.Enemy` and the record modules; every other `Game.State` module uses `Core`; `Typing` and `Round` also use `Score`, and `Hits` uses `Round`; `Game.State` is on top.

## Setup

```
git clone --recurse-submodules <repo>
# or, in an existing clone:
git submodule update --init --recursive --depth 1
```

The dev shell is the flake's default (`direnv allow` with nix-direnv, or `nix develop --accept-flake-config`).

## Run

Nix flake builds only see git-tracked files. After adding a file, run `git add -N <file>` before building.

There are two builds of the game (ADR 0007), each the wasm frontend plus the server:

| Build | Flake package | What it is |
|---|---|---|
| Deployed | `.#haskell-nix` (the default, so plain `nix build`) | the published page: the defaults in code, no Settings button or page, stored settings ignored |
| Local | `.#local` | the playtesting tool: the same game with the Settings page, which is also a panel over the Game page, and its own browser storage for settings and progress |

```
nix build .#haskell-nix --cores 4 -L              # the deployed build; result/ is the output
cd result && ./backend                            # serves http://localhost:8000

nix build .#local --cores 4 -L -o result-local    # the local build
cd result-local && ./backend                      # serves http://localhost:8000 too, so stop the other first or pass --port
```

The local build is the cabal flag `local-settings` of `frontend` (`default.nix` sets it for `.#local`), which defines `LOCAL_SETTINGS` for the C preprocessor and lists `Frontend.Settings`. The pragmas are in `Frontend.Page` (the page and its button, and the Game page's button and panel) and `Frontend.Storage` (which build it is, so what it stores). `common` has no flag: what both builds do with storage is pure (`Game.Build`) and tested whichever is built. The two share no `localStorage` key, so they can be served from one origin: the deployed build keeps progress in `typewizard.save`, the local one in `typewizard.local.save` and its settings in `typewizard.local.settings`.

Use `--cores 4`: all cores can run the machine out of memory.

In the dev shell, `ob-run` (or `cabal build`) works for quick native iteration; the wasm build is the one that counts.

## Tests

The pure tests (`common/test` and `renderer/test`, HUnit) run as flake checks (`common-test` covers settings, the defaults file, both builds' storage, save, words, `step` (spawning, the typing table, scoring, Hits, Round end, settings changed during a Round and the panel's pause) and `buildScene`; `renderer-test` the renderer's pure layer):

```
nix build .#checks.aarch64-darwin.common-test --cores 4 -L    # use your own system in place of aarch64-darwin
nix build .#checks.aarch64-darwin.renderer-test --cores 4 -L
```

Each prints `Cases: N  Tried: N  Errors: 0  Failures: 0`. New test files need `git add -N` first, like any file. Browser behaviour (the Reflex wiring, the JS seam) has no automated test; it is checked by driving the built page in headless Chrome.

## Gates

AGENTS.md names no gates; the ones used for each ticket are:

1. `git add -N <new files>`, then `nix build .#haskell-nix --cores 4 -L` (wasm and native) and `nix build .#local --cores 4 -L -o result-local`, and `tools/check-builds.sh result result-local`, which fails unless the deployed build is free of the Settings page, its panel and the panel's button, and the local one has them. Search `nix log` for warnings from our modules with `\.hs:[0-9]+:[0-9]+.*warning` (the lines carry terminal link escapes, so `warning: [GHC` matches nothing): the cabal files carry `-Wall` and `-Werror` flags for the important warnings, and the policy is none.
2. `nix build .#checks.<system>.common-test --cores 4` and `.renderer-test`.
3. Browser behaviour is driven in headless Chrome against the built page (see "Renderer" below).

An up-to-date build runs no compiler, and `--rebuild` on `.#haskell-nix` or on a check recompiles none of our modules. To force a warning check, build first, list our package derivations, and rebuild each one you need, searching the `-L` output (a "may not be deterministic" error after the compile is harmless):

```
nix-store -qR $(nix path-info --derivation .#haskell-nix .#local .#checks.<system>.common-test .#checks.<system>.renderer-test) \
  | grep -E -- '-(common|frontend|renderer|backend)-(lib|exe|test)-[^/]*\.drv$'
nix build '<derivation>^*' --rebuild --cores 4 -L
```

## Renderer

`renderer/` is a cabal library listed in `cabal.project` beside `common` and `frontend`. The interface is spec section 5 (`Renderer`): `Scene`, `Camera`, `Node`, `Anchor`, `Transform`, `Colour`, `V2`, `Viewport`, `Frame`, `initRenderer`, `getViewport`, `startRenderLoop`. `V2` is the only addition (the spec uses it without defining it). `frontend` imports `Renderer` only; `Renderer.Internal` (flatten, camera matrix, packing) is exposed for the tests and is not to be imported by the game.

How a frame works:

- JS owns requestAnimationFrame (`static/src/js/renderer.js`, `window.TypeWizardRenderer`). Once per frame it calls a Haskell callback, which is a `wrapper sync` JS FFI export, so it runs inside JS's rAF task. The callback gets the rAF time (seconds) and the canvas CSS size, runs the pull function (`Frame -> IO (Maybe Scene)`; `Nothing` keeps the last scene, redrawn at the current size), flattens, packs, and makes one `unsafe` JS FFI call `draw(handle, memory, ptr, count)`. JS builds a `Float32Array` over wasm memory at call time (never cached: memory growth detaches it) and issues the single `drawArraysInstanced`. This path does not use jsaddle: jsaddle's JSON round trips are used only for `create` and `viewport`, once per canvas.
- The packed buffer is an 18-float header (world matrix then overlay matrix, column-major 3x3) and 13 floats per instance (`kind glyph space a b c d tx ty r g b a`); the layout is in the `Renderer.Internal` header and mirrored at the top of `renderer.js`. A square, triangle, dot (dot grid) or glyph (text) is one instance of one unit quad; the shader picks the shape.
- No clear colour exists in a `Scene`, so the background is the first world node (a large `Square`).
- The glyph atlas is the Spleen 8x16 bitmap font (BSD 2-Clause, `static/src/fonts/spleen-LICENSE`), printable ASCII `!` to `~`, drawn pixel by pixel into a texture when the canvas is created, so text is there from the first frame. Each glyph has a one pixel clear gutter round it. A letter is 0.5 wide and 1 tall in units of the text height argument (`glyphAspect`, 8 pixels over 16) and is centred vertically on the text position.
- Pixels are blended, not smoothed (ADR 0008): the glyph shader maps a screen pixel to a font pixel and, per axis, keeps the font pixel flat except within one screen pixel of its edge, where it blends with its neighbour (`fwidth` of the texel coordinate gives the width of that band). A font pixel may therefore cover a fractional number of screen pixels and still looks even, on a 1x or a 2x screen and at any window size; nothing is snapped, so Words move smoothly in screen pixels.
- The overlay has its own height: `Camera`'s third field, `cameraOverlayHeight`, is how many units the overlay shows from top to bottom, whatever `cameraWorldHeight` is. The game gives the HUD 26 units (`Game.Layout.hudViewHeight`, 416 field game pixels of 1/16 unit), so its pixel stays that of a 26-unit view while the field shows 35 (the `worldHeight` setting).
- The canvas backing store is CSS size times `devicePixelRatio`, read each frame (the CSS size comes from a `ResizeObserver`; the ratio is read directly because it can change with no size change).
- The loop stops itself when `canvas.isConnected` is false (checked once per frame). Reflex attaches a new canvas a moment after building it, so a canvas gets up to 120 frames to arrive. Leaving the page removes the canvas; entering again builds a new canvas and a new loop.
- If WebGL 2 is unavailable `initRenderer` returns `Left` and the game page shows the message (`p.game-error[data-error=renderer]`).
- On the native build (server-side render) the FFI half is compiled out; the renderer is never started there.
- `window.TypeWizardRenderer.stats` counts `created`, `started`, `stopped`, `frames` and `draws` for tests.

### Browser checklist (the JS executor has no automated test)

Serve the built page (see "Deploy") and open the Game page (Play). Check:

1. A dark window with a white square in the middle and a dot grid; from the first Enemy on (see "Game network") coloured squares with Words arrive; the Menu button is clickable. (The ticket 15 demo text is gone.)
2. Resize the window: the square stays centred and 1.2 world units wide (the default 35-unit world height is the window height; it was 26 before the fun-mechanics spec), the dots keep their 2-unit spacing, nothing stretches, and text keeps its 8 by 16 pixel look at the new scale with evenly blended pixel edges.
3. Change the device pixel ratio (drag the window between screens, or browser zoom, or DevTools device toolbar DPR): the picture stays sharp and the same size in CSS pixels. `canvas.width` is CSS width times `devicePixelRatio`.
4. Click Menu: `TypeWizardRenderer.stats.stopped` becomes 1 and `frames` stops growing. Play again: `started` is 2 and `frames` grows.
5. WebGL unavailable (start Chrome with `--disable-gpu`, or run `HTMLCanvasElement.prototype.getContext = () => null` before load): the Game page shows `WebGL is not available in this browser...` and no blank canvas; Menu still works.
6. DevTools console: no errors while it runs.

Results of the run for ticket 15 are in `.scratch/type-wizard/issues/15-renderer-and-empty-game-page.md`. The scripted version used a Chrome DevTools Protocol client (resize with `Emulation.setDeviceMetricsOverride`, pixels from `Page.captureScreenshot`).

## Game network

`Frontend.Game.gameCanvas` (per visit to the Game page): the render pull, run by JS's rAF once per frame, fires an `Aspect` when the viewport aspect changed (always on a visit's first frame) and then one `Tick` (the Frame time); entering the page fires `Start seed save` (seed from `Date.now()` and `performance.now()`, and the app's current `Save`, see "Scoring"). A key pressed after a frame is handled after that frame's `Aspect` and `Tick` (the pull fires them inside the frame callback, and a key event cannot arrive until it has returned), which is what the Visible Word rule relies on (see "Typing"). `mergeWith` joins the inputs into one event, `foldDyn` runs `Game.State.step` over them with the app's current Settings, which the state keeps as the ones in force (`GameState.liveSettings`, see "Changing settings during a Round"), and `performEvent_` on `updated gameState` is the only writer of an `IORef (Maybe GameState)`. The pull peeks that cell (`Nothing` before the first state, then a fresh `buildScene` every frame, with the state's `liveSettings`). Never an `MVar`.

`step` so far: Start, Tick (move, park at 1.1, spawn; see "Spawning"), Aspect, typing (`Key c`, `Tab`; see "Typing"), `Blur`, `Focus` and `Click` (see "Hits, Lives, Round end, Summary and blur") and `SettingsPanel` (see "The settings panel"). The Word of a new Enemy is chosen by its start letter (see "Words and start letters").

Dev hook (both builds): open the Game page with `?hook` (for example `http://localhost:8765/type-wizard/?hook`) and read `window.TypeWizardGame.state()` for a JSON summary of the state (phase, stage, spawned counts per Stage, Enemies with word, stage, x, y, distance, and for typing: `focus` (`{enemy, k}` or `null`), `locked`, `correct`, `wrong`, `typos`, `kills`, `accuracy` in percent, `wpm`; for scoring: `streak`, `bonus`, `roundPoints`, `longestStreak`, `meter` (0 to under 1), `groupCompletedAt` (Round time of the latest group-completing Kill, or `null`); for Hits and Round end: `lives`, `maxLives` (the Lives the Round started with), `graceActive`, `graceRemaining` (seconds, or `null`), `paused`, `panelOpen`, `windowFocused`, `roundTime`, `sinceSpawn` (seconds of Round time waited for the next spawn), and `roundResult` (`null` until Over, then `{points, wpm, accuracy, kills, longestStreak, streak}`)). Without `?hook` nothing is written. To make a quick run, use the local build and set `localStorage['typewizard.local.settings']` (for example `{"intervalStart":0.6,"intervalEnd":0.6,"enemySpeed":5,"enemiesPerStage":10,"lastStage":2}`; only the values to change, see "Settings and saved progress") before the page loads, with saved progress in `typewizard.local.save`. The deployed build ignores stored settings: to run it with other values, change `common/defaults.json` and rebuild.

### Spawning

**Stages.** A Round climbs through Stages numbered 1 to 6; a Stage's Words are two letters longer than its number (`Game.State.Spawn.stageLetters`), 3 to 8 (the word list goes up to 14). It starts at the `firstStage` setting ("First Stage", default 1), moves to the next after `enemiesPerStage` spawns ("Enemies per Stage", default 100) and stays in the `lastStage` one ("Last Stage", default 6, never below the first in the settings) until the Round ends. It never goes back a Stage (see "Changing settings during a Round"). An Enemy keeps the Stage it spawned in, which colours it (the six colour settings `stage1Colour` to `stage6Colour`, "Stage 1" to "Stage 6").

**When.** The first Enemy of a Round has no wait: it spawns on the first Tick that can (Running, not paused, a Word to draw), which is the first Tick after `Start` unless the window lost focus before it. Every other Enemy waits from the previous spawn, along the per-Stage ramp (`spawnInterval`: `intervalStart` before a Stage's first Enemy to `intervalEnd` before its last), so the first Enemy of a later Stage waits `intervalStart`. A spawn made on time keeps the time past its wait; the first spawn and an owed one restart the wait from zero, and so does the one that a shortened wait makes due at once (`Game.State.Spawn.waitedAfter`).

**Where** (`spawnDistance cfg aspect angle letters`). A spawn draws one random angle and puts the Enemy on that ray from the Player, at the smallest distance where its square and its Word's text are both wholly outside the **slide window**, plus `spawnRadius` ("Extra spawn distance", default 0, 0 to 100). The slide window is the default view widened on each side by `cameraFollow` times its half-width and heightened by `cameraFollow` times its half-height. The distance depends on the angle, the Word's length, the aspect, `worldHeight` and `cameraFollow`, not on where the Camera is. At the defaults on 16:9 a 3 letter Enemy appears 19.75 units away straight below, 21.05 straight above, 35 to a side and up to about 40.8 towards an upper corner, and its first part shows after 1.75 to 3.7 s (median 2.5; an 8 letter Word up to 3.9, at the default Enemy speed of 1). The Word hangs below its Enemy, so above it is the Word that leaves the window last and below it is the square.

The aspect is the one the page last reported. The page reports it before the first `Tick` of a visit, and `Start` keeps it, so the first Enemy never uses the 16:9 the state assumes until then.

Spec: `.scratch/calmer-view/spec.md` section 1, ADR 0001. Tests: the "first Enemy", "ramp", "stages" and "spawn place" groups of `common/test/StateTests.hs`; its "determinism" group pins what a seed gives, one Round through all six Stages included (spawn Ticks, Words, Stages and places), and the "stages" group that every spawned Word has its Stage's length, whatever else the list holds.

### Words and start letters

A new Enemy's Word has the current Stage's length, and its first letter (the start letter) depends on the carried Words: those of every Enemy of the Round, of every Stage, Visible or not (see "Typing"). A hidden Word takes its letter like any other. `Game.Words.drawWord` takes those Words with the closest Enemy's first:

1. While some Available Letter (one that no carried Word starts with) has a Word of that length, a Word of that length's bag that starts with any Available Letter is taken. Letter and Word are picked in one step, so a letter with more Words comes up more often.
2. Otherwise a letter is repeated: of the letters that start exactly one carried Word, the one of the closest Enemy at that moment (after the Tick's movement; compared as for Focus, so a tie goes to the earlier spawn), and a Word of the bag with it. A letter with no free (not carried) Word of that length is skipped for the next closest.
3. No letter starts more than two carried Words, and no two carried Words are equal. If no letter can be used, nothing spawns.

There is no record of the letters in use: they follow from the carried Words, so a Kill releases its letter.

**The bag.** One bag per Word length, held in `GameState.bags`: the Words of that length still to draw, all of them at the start of a Round. A spawn takes one of the bag's Words that fit (an allowed start letter, not carried) at random, each with the same chance, from the Round's seeded generator, so a seed gives a fixed sequence of Words for the same inputs. A freed letter therefore comes back only as often as its share of those Words. The 10 latest draws of the length (at most its Word count less one) are left out while another Word fits; when only they do, one of them is taken. When the bag holds no Word that fits and the length's list does, the Words of the letters being tried go back into the bag, the carried ones excepted, and every other letter's Words stay as they were. So a Word returns only after every other Word of its start letter and length has been drawn or while the rest are carried. With the embedded list, no letter goes back while the Round holds 20 or fewer Enemies; with more, letters with a few Words of a length (`q` and `z` in Stage 1) run out and bring theirs back each time they are the ones to use.

**Owed spawn.** When a spawn falls due and no Word can be drawn, `spawnOwed` is set and every Tick tries again; the Stage counters do not move. Only that one spawn is owed: it is made on the first Tick a Word can be drawn, and the next follows a full spawn interval later. With the embedded list (no Word of 3 to 8 letters starts with `x`) the limit is 49 Enemies in Stage 1 and 50 in later Stages. Each length's bucket and bag keep their Words by start letter, so neither a spawn nor a Tick with a spawn owed walks the list.

Spec: `.scratch/better-words/spec.md` section 2. Tests: `common/test/WordsTests.hs` and the "start letters" and "owed spawns" groups of `common/test/StateTests.hs`.

### Typing

Spec section 4's table is `Game.State.step`'s `Key` and `Tab` rows (the letters in `Game.State.Typing.keystroke`), tested row by row in `common/test/TypingTests.hs`. The state holds `focus :: Focus` (`NoFocus`, `Focused enemyId k`, `Locked enemyId k`) and counters `correctKeys`, `wrongKeys` (Focused Typos plus wrong letters while Locked), `typos`, `kills`, `roundTime` (sum of the clamped Tick steps) and `firstKeyAt`. `accuracy` is a percentage (100 with no Keystrokes); `wpm` is (correct characters / 5) over the minutes of `roundTime` from the first Keystroke (correct or wrong) to now, and 0 before any time has passed. A Typo calls `onTypo` and a Kill `onKill` (`Game.State.Score`), where scoring happens (see "Scoring"). Only a-z `Key`s count; keys are ignored unless Phase is Running. The closest Enemy is chosen by distance compared to a millionth of a unit (parked Enemies are equal up to rounding, so that is a tie that goes to the earlier spawn).

**Visible Words.** With nothing Focused, a letter picks the closest Enemy among those whose Word starts with it and is Visible (`Game.State.Typing.wordVisible`). A Word is Visible when its text (`Game.Layout.wordTextSize`, centred `wordOffset` below the Enemy: the letters, not the backing plate, as the Scene draws them) overlaps the screen's rectangle by more than an edge (more than 1e-9 units on both axes, so rounding cannot make a touching Word Visible). The rectangle is `worldHeight` high, `worldHeight` times the aspect wide, and centred on the Camera's centre as the last frame drawn had it (`cameraNow`), mid-slide or easing back included. The HUD and the page's controls over the canvas hide nothing. A letter that starts only hidden Words changes nothing: no Keystroke, no Typo, no change to Streak, Accuracy or the WPM clock. A Focus does not depend on visibility: it lasts until the Kill, Tab or Round end even if the Word leaves the screen (a narrowed window, say). A spawn still reads every Enemy's Word (see "Words and start letters"). A new Enemy starts off screen (see "Spawning"; only a Camera slid past the slide window can show one at once), so a scripted browser check has to wait until its Word is on screen before typing it. The Enemies in the state are one Tick further on than the last frame drew them, so a Word can be Visible one frame before it is drawn.

At a `playerMargin` above 1.9 (the default is 3) a parked Enemy's Word is Visible wherever the margin clamp lets the Camera be. With a smaller margin, an Enemy parked below the Player can be hidden for a moment after a slide upwards, until the Camera has eased far enough back. A view much narrower than it is high hides some parked 3 letter Words (4 letter ones only when far narrower still) for as long as it stays that narrow (the limits, 1/45 of the height at the old 26-unit view and 1/14 at height 8, were measured with the old text size and not re-measured). No rule prevents either (see the calmer-view ticket 03 comments).

Spec: `.scratch/calmer-view/spec.md` section 3, ADR 0003. Tests: `common/test/VisibilityTests.hs`.

The key shim is `static/src/js/keys.js` (`window.TypeWizardKeys.attach(canvas, callback)`, loaded in the page head; `Frontend.Game` calls it with a jsaddle `function` that fires one message (a letter, `Tab`, `Enter`, ...) through `newTriggerEvent`). It listens to `keydown` on `window` (capture phase) only while the canvas is connected and removes itself when it is not (checked on each key and once per frame), so Start and Settings keys, Tab navigation included, are untouched. It calls `preventDefault` for Tab itself, ignores `event.repeat`, and reports `a-z` / `A-Z` as lowercase. A key with Ctrl, Meta or Alt is ignored and left to the browser (so Ctrl+Tab, Ctrl+C, Ctrl+F and the like still work, and none is a Keystroke or a Typo); Shift is fine. Plain `/` and `'` also get `preventDefault` (Firefox opens quick find on them and the find bar would take the letters that follow; they stay non-Keystrokes). Other keys (F-keys, Backspace, Space) are left alone and are not Keystrokes. The browser check is `scratchpad/t23-browser.mjs keys` of ticket 23 (see its Answer). `TypeWizardKeys.stats` (`attached`, `detached`, `sent`, `active`) is for the browser check. Enter, Escape, `Other`, `blur`, `focus` and `mousedown` are reported too (see "Hits, Lives, Round end, Summary and blur"), and `stats.events` counts them. While the settings panel is in the page, the shim reports and prevents nothing but `blur` and `focus` (see "The settings panel").

### Scoring

`Game.State.Score`: a Kill increments `streak` first, then pays `1 + floor(streak / group size)` into `roundPoints` (group size is the `streakGroupSize` setting in force at the Kill; no cap). A Typo sets `streak` to 0 at once; Tab and wrong letters while Locked never touch it (a Locked wrong letter is not a Typo). `streakBonus st = streak / group size` and `meterFill st = (streak mod group size) / group size` are derived, so a Typo clears them with the Streak. `runKills` (consecutive Kills this Round, cleared by a Typo) feeds `longestStreak = max run`, which counts from 0 at Round start whatever Streak was carried in (carried 7 plus 5 Kills: Streak 12, Longest Streak 5). `groupCompletedAt` is the `roundTime` of the latest Kill that completed a group (cleared by a Typo): the meter then reads 0 (full-then-clears is that moment; the animation, ticket 22, reads the record).

`Start seed save` takes the saved progress and reads only the Streak from it (Bonus and meter follow from the Streak; the saved Bonus is ignored and re-derived with the group size in force). `Frontend.Game.gameCanvas` receives the app's `Dynamic Save` and reads it at `Start`; it returns an `Event (Save -> Save)` (`progressSave`: Streak and the derived Bonus, the rest of the save untouched) fired by every new state in which a Kill or a Typo just happened, and the Game page hands that to the page switch's `saveEdit`, so it reaches the build's save key (`typewizard.save`, or `typewizard.local.save` in the local build) in the same propagation (a Typo shows `streak: 0` in `localStorage` at once). If the group size setting changes between sessions, the stored Bonus stays as written until the next Kill or Typo; the Round never trusts it.

`Game.Scene.World` draws the meter and `Game.Scene.Hud` the overlay (the meter below is the rest view; its animations and the Hit feedback are in "Hit and Streak feedback"): right after the Player comes one `Group` at the Player holding the meter (a 2 x 0.25 track `#2a3140` centred 1.6 above, and a fill of `(streak mod group) / group` of the width, left aligned, in `shotColour`; no fill node at 0) and the "+N" label (left edge 1.4 right of the Player, bar height, 0.8 high, `AnchorLeft`, in the same colour; absent at Bonus 0). The overlay (world-height units, origin at the screen centre) holds "Points N" (the Points Counter, which trails `roundPoints` while Plus Signs are in flight; see "Shot and Plus Signs") right-anchored at the top-right, and "Streak N" centred at the bottom, in the letter default colour; top-left (Lives) and bottom-left (Esc hint) are empty for ticket 19. `shotColour :: Settings -> Int -> Colour` (argument: the Streak) is the 11-stop ramp: stop = `min 10 (streak / group size)`, each channel linearly interpolated between the settings' `shotStartColour` and `shotEndColour` (display values, not linear light), so it spans 10 groups whatever the group size. Ticket 20 reuses it for the Shot.

### Hits, Lives, Round end, Summary and blur

`Game.State.Hits`: after the Enemies move in a Tick, an Enemy within `contactDistance` (+1e-6 for rounding) of the Player with no Grace Period active is a Hit: `lives - 1` and `graceStart = Just roundTime`. Several touching Enemies are still one Hit per moment. Grace is active while `roundTime < graceStart + gracePeriod`; the first Tick at or after that clears it and, if an Enemy still touches, the next Hit comes at once with its Grace starting at the scheduled end of the last one (so a parked Enemy costs a Life every Grace Period with no drift). A Hit never touches the Streak, and Enemies are not removed by touching. The Lives are `startingLives` as it was at `Start` (kept in `maxLives`), and a Grace Period lasts as long as `gracePeriod` said at its Hit (kept in `graceLength`); the Grace clock is Round time (the clamped Tick sum), so pauses and hidden tabs never count.

At 0 Lives `endRound` (`Game.State.Round`) makes the Phase `Over`: Focus and Lock drop, Enemies are discarded with no Points, and `roundResult :: Maybe RoundResult` (`resPoints`, `resWpm`, `resAccuracy`, `resKills`, `resLongestStreak`, `resStreak`) is set. Over ignores every input but `Start` and `Aspect`, so counters, `roundTime` and so WPM and Accuracy are final. `roundEnded old new` is `Just result` only for a Running to Over pair. The Round's Points end with the Round: nothing is banked or saved at Round end (the Streak and Bonus were saved at each Kill or Typo, so the save after a Round differs from the one before only in them), and abandoning (Menu, Escape) changes nothing either.

The Round Summary is a DOM panel (`div.round-summary[data-summary]`, in `Frontend.Game`) shown while `roundResult` is set: a table whose rows are `tr[data-row=points|wpm|accuracy|kills|longest|streak]` in that order (`Game.Summary.summaryRows`; WPM and Accuracy to one decimal, Accuracy with `%`), then "Play again" and "Back to start". "Play again" and Enter (only while Over) fire `Start` with a fresh seed and the current `Dynamic Save` (so the Streak carries; the Round's Points do not); "Back to start", Escape and the Menu control go to the Start page. The key shim also reports `Enter` (not when a button or link has the focus), `Escape` and `Other` (any other key), and listens to the window's `blur`, `focus` and `mousedown` (reported as `Blur`, `Focus`, `Click`), all only while the canvas is attached.

Blur: `Blur` sets `paused` (Running only) and clears `windowFocused`; a paused `Tick` only moves `lastTime` (dt 0, so nothing moves, spawns or advances Grace, and there is no jump when it resumes), and `Focus` sets `windowFocused` again. While paused, the first `Key` (any key), `Tab` or `Click` after `Focus` clears `paused` and is swallowed (it is not a Keystroke); before `Focus` they do nothing. A DOM overlay `div.paused-overlay[data-paused]` reads "Paused, click or press any key to resume". Blur freezes the Round logic only: `buildScene` still gets the frame time (spec section 14, item 7). Blur while Over or Idle does nothing. Opening the settings panel is the other pause (see "The settings panel"); the overlay is not shown while the panel is open.

HUD: `Game.Scene.Hud` draws the Lives row at the overlay's top-left (one 0.4 square per Life the Round started with, 0.2 apart, white while kept, `#2a3140` once lost), and "Esc: menu" (1 high like the other HUD lines, since the font has one size; `#7d8590`, left-anchored) bottom-left. The overlay is `hudViewHeight` (26) units from top to bottom whatever the world height, so the Lives row, the margins and the text are the same fraction of the screen at any view setting, and the Hit flash covers that overlay. The DOM Menu control moved to the top-centre so the top-left corner is free for the Lives.

### Draw Order

World nodes, back to front: the background, the dot grid, the Player, the Streak Meter group, every Enemy square, every Word, the Cursor, then the Kill records, oldest first; the HUD and the Hit flash are overlay nodes. Words go farthest from the Player first, so the nearest is on top (`distanceKey`, the millionth-of-a-unit comparison the Focus choice uses; ties go to the lower Enemy id), and the order is worked out each frame in `Game.Scene.World`. A Word is centred `wordOffset` (1.3) below its Enemy's centre; its text is 0.5 wide a letter and 1 high (`wordTextSize`, which Spawning, Visible Words and the Camera all use). Each Word is preceded by a backing plate in the background colour at the opacity of the `wordPlateOpacity` setting ("Word plate opacity" in the Colours group; default 0.5, 0 to 1), sized by `Game.Layout.wordPlateSize`: the text plus `wordPlatePadX` (0.1) at the sides and `wordPlatePadY` (0.05) above and below, so it runs from 0.75 to 1.85 below the Enemy's centre, clear of its own square. The letters are fully opaque. A plate dims whatever is behind it (the Player, other squares, farther Words) and does not hide it: at the default they show through, and of two overlapping Words the nearer reads over the farther. At 1 a plate hides what is behind it, at 0 it cannot be seen. Spec: `.scratch/game-improvements/spec.md` section 2.

### Shot and Plus Signs

One `KillAnim` record (`Game.KillAnim`) per Kill is appended to `GameState.killAnims`: `kaStart`, the Player centre (`kaFrom`), the Enemy's position at the Kill (`kaTo`), its Stage (`kaStage`), `kaStreak`, the group size then (`kaGroup`), `kaPoints`, the three durations (`shotDuration`, `plusHold`, `plusFlyDuration`, as the settings had them at the Kill) and `kaSigns`, one `PlusSign {psOffset, psDelay}` per Point, in the order they leave (no draw cap: a Bonus of 40 pays 41 Points and draws 41 signs; timings 1.0 s fly and 0.15 s hold per `.scratch/game-improvements/spec.md` section 6). The step only appends a record at a Kill and drops expired ones on a Tick; `Game.Scene.World.killNodes` evaluates and eases them at `Frame.time`, so the Scene holds only positions, scales and colours.

- **Time base.** Records and the builder use the rAF timestamp in seconds: a record starts at `lastTime` (the previous Tick's raw timestamp; 0 before any Tick), so a Kill, which comes from a key event, starts up to one frame early. `roundTime` (the clamped clock) is not used. A record expires on the first Tick whose timestamp reaches its end (`killAnimEnd`: the last sign's end, that is the Shot's arrival plus the hold, that sign's delay and the fly), in every Phase: a paused (blurred) Round still expires, because Ticks still arrive, and the builder's clock never pauses (spec section 14 item 7). `Start` clears the records.
- **Round end.** `endRound` keeps `killAnims`. In `Over` a Tick only expires records (it does not even move `lastTime`), so the Plus Signs finish behind the Summary and the rest of the state stays frozen.
- **Streak value.** The Shot and the Plus Signs use `rampColour cfg kaGroup kaStreak` (`shotColour` with the group size of the Kill) with `kaStreak` the Streak after the Kill (the Kill increments it first), as the meter does: carried Streak 9 and a Kill gives Streak 10 (stop 1) and 2 Points.
- **Shot.** A `Triangle` 0.5 by 0.3 (apex along +x at rotation 0) whose centre goes from the Player to the Enemy position with quadratic ease-out (`1 - (1 - p)^2`), rotated by `atan2` of the travel, for `shotDuration`. At arrival it is no longer drawn.
- **Dying Enemy.** The logic removes the Enemy at the Kill (Focus and typing never see a Shot in flight). The spec says the Enemy is removed on arrival, so the builder draws a 1.0 square in its Stage's colour at the recorded position, without its Word, until the Shot arrives. Each record draws its dying square, then its Shot, then its Plus Signs (see "Draw Order").
- **Plus Signs.** At arrival (`kaStart + shotDuration`) each sign appears at the Enemy position plus its offset (uniform in the disc of `plusSpreadRadius`), holds `plusHold`, waits its turn (see "Leaving one by one"), flies to the Player over `plusFlyDuration` with `p^2`, and over the last 0.15 s shrinks to 0.3x and fades (alpha 1 to 0). It is a `Group` of two overlapping `Square`s (a 0.5 by 0.1 bar and a 0.1 by 0.5 bar). Constants that are not settings are in `Game.Layout` (`plusShrinkTime`, `plusShrinkScale`, ...). The random places come from `GameState.animRng`, a generator derived from the Round's seed (`seed xor` a constant) and separate from `rng`, so animations never change the Words or spawn angles of a seed.
- **Leaving one by one.** The i-th of a Kill's n signs (from 0, in creation order; the places are random, so the order on screen is too) leaves its hold after `i * gap`. `Game.KillAnim.signGap` gives the gap: `plusStagger`, or `plusStaggerMax / (n - 1)` when that is less, so the last sign leaves at most `plusStaggerMax` after the first; a single sign leaves at once. The two are Animation settings, `plusStagger` ("Plus Sign gap (s)", default 0.08, 0 to 60) and `plusStaggerMax` ("Plus Sign longest stagger (s)", default 1.5, 0 to 60); with either at 0 the signs leave together. At the defaults up to 19 signs are 0.08 s apart and from 20 the gaps squeeze (41 signs: 0.0375 s). The delays are written into the record (`psDelay`) at the Kill from the settings then in force, so drawing, the Points Counter, expiry and the signs still flying at Round end all follow them.
- **Hook** (`?hook`) gained `lastTime`, `killAnims` (records held), `shots` and `plusSigns` (in flight and on show at `lastTime`; frozen in `Over`, where `lastTime` stops), and `anims` (start, end, endpoints, Streak, Points, signs).
- **Points Counter.** `roundPoints` rises at the Kill, but the HUD "Points" line lags it. `Game.Scene.Hud.pointsCounter`, at `Frame.time`, is `roundPoints` minus the Plus Signs not yet finished (`t < signEnd k p`, over every record in `killAnims`), so a Kill's signs are all pending from the Kill itself (the line does not move while the Shot flies) and each adds one as it reaches the Player. In `Over` it is the true `roundPoints` at once, however many signs still fly. There is no state field. As the signs leave one by one and all fly for the same time, a Kill's Points arrive at the gaps they left with: at the defaults the line climbs from 1.27 s after the Kill, one every 0.08 s for a small Bonus and over 1.5 s at most (a very large Bonus raises it by several per frame). Only this line is deferred: the Streak line, Meter, "+N" label and Round Summary are immediate, and so is the `?hook` `roundPoints` (the hook does not report the counter). Spec: `.scratch/game-improvements/spec.md` section 6.
- **Tests:** `common/test/AnimationTests.hs` (records, Shot positions and colours, Plus Sign timing, one sign per Point, the stagger, expiry, Round end, the Points Counter). Browser check (local build): seed `typewizard.local.settings` with slow animations (`shotDuration` 1, `plusHold` 1, `plusFlyDuration` 2, `plusSpreadRadius` 2) and `typewizard.local.save` with a Streak of 7, open `?hook`, and compare screenshots with the hook counts. The Points Counter climbs while a Kill's signs land, over `plusStagger` times one less than their number (at most `plusStaggerMax`): with `plusStagger` 0.5, `plusStaggerMax` 5 and a Streak of 79, a Kill's 9 signs land 0.5 s apart. To screenshot chosen moments, have a script that runs before the page's own replace the `requestAnimationFrame` timestamp with one set by hand.

### Camera

`GameState.camera` is a `CameraAnim` record (`Game.Camera`): `caStart` (the Tick clock), `caFrom` (the start centre), `caTarget` and `caTau` (`cameraTimeConstant` as it was when the record was made). `Game.Scene.buildScene` puts `cameraCentreAt frame.time st.camera` as `sceneCamera`, with `centre(t) = target + (from - target) * exp (-(t - start) / tau)` (before the start it is `from`; a `tau` of 0 or less is the target). The dot grid is a world node, so the renderer anchors it to that centre (it scrolls with a pan, in whole spacings); the background square follows the Camera; the Player, Enemies, Words, Streak Meter, "+N", Shots and Plus Signs are in world coordinates; the HUD is overlay and never moves. The step never changes the Camera on a Tick.

- **When a record is made.** `step` wraps the rules (`stepRules`) and, when the Focused Enemy's id differs from before the input (Focus starts, Kill, Tab, Round end), computes the new target and makes a new record only if it differs from `caTarget`. Typing more letters, a Typo (Lock), Ticks and a moving Enemy change nothing. The new record starts at `lastTime` from `cameraCentreAt lastTime` of the old one, so a retarget in the middle of a pan or a return is continuous with the last frame drawn. Like Kill records it starts up to one frame early (a key event falls between two frames; 0 before any Tick).
- **Target (`cameraTarget cfg aspect player enemy`).** The default view is the Camera centred on the Player: half-height `worldHeight / 2`, half-width that times the aspect. Per axis the shift is the larger in magnitude of `follow` and `intoView`, then clamped to `max 0 (half - playerMargin)` either way so the Player (the origin) stays at least `playerMargin` inside every edge. `follow = cameraFollow * offset` of the Enemy from the Player (default 0.1, range 0 to 2: every Focused Enemy slides the Camera part of the way, less the closer it is, no minimum). `intoView` is the smallest shift from the default view that puts the whole of the Word's text at least `cameraInset` (default 0.1) inside the edge, and 0 if it already is, wherever the Enemy's centre is. The text is the letters, not the backing plate: `Game.Layout.wordTextSize`, centred `wordOffset` below the Enemy, the numbers the Scene draws with. Where the text does not fit between the two insets (a very narrow or low view), `intoView` centres it. `follow` and `intoView` point the same way except at extreme settings (the Word hangs below its Enemy, so with a large inset in a low view an Enemy a little above the Player can need a shift down). The Settings field is `playerMargin` (the type-wizard ticket says "cameraPlayerMargin"). Spec: `.scratch/calmer-view/spec.md` section 2, ADR 0002.
- **Held target.** The target is computed once, from the Enemy's position and Word at the moment of Focus, and held while the Word is typed (Focused, Locked, more letters); the Enemy is never chased. Its square may be partly outside the held view until it comes closer. The Word moves in a straight line with its Enemy and the view is convex, so a Word that is wholly inside the held view stays inside if it is also inside where the Enemy parks. That holds when the view is at least big enough for a parked Word and `playerMargin` is at least half the Word's width (2 units for 8 letters) and 1.8 (the text's bottom below the Enemy's centre); the default 3 is enough. With a smaller margin, a large shift can leave the Word cut at the opposite edge as its Enemy nears the Player. (The figures that follow were measured with the old text size and 26-unit view, and not re-measured.) At margin 1 and otherwise the shipped defaults this happens at the sides of narrow views (square or narrower, up to 0.66 units at aspect 0.46) and at the bottom of very wide ones (up to 0.17 units at 32:9), not from 4:3 to 21:9. No rule prevents it (see the calmer-view ticket 01 comments). A Kill, a Tab or Round end (`endRound` drops Focus, so Over eases back behind the Summary; the builder's clock does not stop, but `lastTime` and so the hook's `camera.centre` freeze in Over) retargets to the Player with the same time constant. `Start` resets the Camera to rest on the Player (no easing; a "Play again" from a not yet converged Over Camera jumps, usually imperceptibly as the return takes a few time constants). `Aspect` while Focused does not retarget.
- **Margin against inset.** The Player margin and the inset conflict when the Enemy is far: at the default height 35 and an aspect of 0.3 (half-width 5.25) the horizontal clamp is 2.25 units, while the 8 letter Word of an Enemy 7 units to the right, only its start on screen (text from 5 to 9), needs 3.85, so the pan leaves it cut (the Enemy still approaches). The Player margin wins. With a margin larger than the half-view the Camera cannot move on that axis.
- **Spawning.** `spawnOne` places an Enemy from the Player position, the view aspect and the settings (`spawnDistance`, see "Spawning"), never from the Camera (spec section 14 item 9); a test spawns with a panned Camera and compares with a game that never Focused.
- **Hook** (`?hook`) gained `camera`: `start`, `from`, `target`, `tau`, and `centre` (evaluated at `lastTime`).
- **Tests:** `common/test/CameraTests.hs`. Browser check (local build): seed `typewizard.local.settings` with `cameraTimeConstant: 1`, slow Enemies (`enemySpeed: 0.5`), `gracePeriod: 10`, `intervalStart: 5`, open `?hook`, type the first letter of an Enemy whose Word is cut by an edge of the view and compare the hook's record with screenshots (Player and dot pixels move, the HUD does not); `scratchpad/check21.mjs` of the ticket run did this in headless Chrome, before the local build, under the key of that time.

### Hit and Streak feedback

Two more start-time records in `GameState`, on the Camera's and the Kill records' clock (`lastTime`, the raw rAF timestamp; the step only creates and expires them, `buildScene` evaluates them at `Frame.time`; the Round-time `graceStart` and `groupCompletedAt` stay as they were because `roundTime` is a clamped, different clock). All durations and the 30% / 25% / 1.4x values are constants in `Game.Layout` (`blinkPeriod`, `blinkDimAlpha`, `hitFlashAlpha`, `hitFlashTime`, `meterGrowTime`, `meterFlashTime`, `meterEmptyTime`, `labelPopTime`, `labelPopScale`, `typoFadeTime`), not settings. Every ramp is linear.

- **Hit** (`hitAt :: Maybe Double`, `Game.State.Hits`). Set to `lastTime` by every Hit (the Tick that noticed it, so a re-Hit at the scheduled Grace end is up to one frame late; the Hit that ends the Round sets it too). `playerAlphaAt st t`: full opacity for `blinkPeriod`, 25% for `blinkPeriod`, ... counting from the Hit (full first), only while `graceActive st`, else 1. So the blink lasts the whole Grace Period, restarts on every re-Hit, stops when Grace ends and never shows in `Over` (Round end clears Grace). While paused Grace is frozen, so the blink goes on. `hitFlashAt st t`: 0.30 at the Hit, linear to 0 at +0.3 s, 0 before and after. It is drawn as one screen-fixed red `Square` at the end of `sceneOverlay` (on top of the HUD), centre (0,0), `worldHeight * aspect + 2` by `worldHeight + 2` so it always covers the view, only while its alpha is above 0. A re-Hit (parked Enemy every Grace Period, or any Hit during an old flash) restarts from 0.30 because `hitAt` is replaced. In `Over` the blink is gone and the flash finishes behind the Summary. `expire` drops `hitAt` once Grace is over and the flash has run out.
- **Meter** (`meterAnim :: Maybe MeterAnim`, `Game.Meter`: `maStart`, `maKind` (`MeterGrow | MeterComplete | MeterTypo`), `maFrom` (a `MeterView`: fill, white flag, Streak for the colour, label bonus/scale/alpha as shown at the event), `maStreak` (Streak after the event)). One record, replaced by the latest Kill or Typo; `meterViewAt st t` evaluates it, or the static view of the Streak when there is none (so with no record the scene is what ticket 18 drew). Grow: the fill goes from the fill shown at the Kill to `(Streak mod group) / group` over 0.1 s. Complete (the Kill that completes a group): the bar is FULL and white for 0.15 s, then empties linearly over 0.25 s in the Streak's `shotColour`; the "+N" label scales 1.4x to 1x over 0.2 s (scale on the `Text` transform, about its left anchor); no label at Bonus 0. Typo: the fill shown falls to 0 and the label's alpha to 0 over 0.2 s, keeping the pre-Typo colour, text and scale; the state's Streak is 0 at once and a Typo with nothing on show makes no record. `expire` drops the record when it ends (the rest view equals its final frame).
- **Back-to-back rule.** A new event starts from the view displayed at `lastTime` (evaluated from the old record), so the display is continuous: Kill after Kill grows from the shown fill; a Kill or Typo during a completion's flash or emptying starts from the shown fill (the white drops); a Typo fades the label from its shown scale and alpha; a Kill during the pop finishes the pop at its own speed (the record then lasts as long as the pop needs). A Kill is evaluated from the Tick clock, so, as for the Shot, it starts up to one frame early.
- **Over.** Records survive `endRound` and finish behind the Summary; `Start` clears them.
- **Hook** (`?hook`) gained `hitAt` and `feedback`, all evaluated at `lastTime`: `playerAlpha`, `flashAlpha`, `meterFill`, `meterWhite`, `labelBonus`, `labelScale`, `labelAlpha` (the last three `null` without a label) and `meterAnim` (`{kind, start, end}` or `null`).
- **Tests:** `common/test/FeedbackTests.hs` (blink, flash, re-Hit, Grow, Complete, Typo, back-to-back, expiry, Over, purity). Browser check: `scratchpad/check22.mjs` of the ticket run (headless Chrome, 1200x800; written before the local build, so under the keys of that time). In the local build it seeds `typewizard.local.settings` (Hit: `enemySpeed` 5, `intervalStart` 6, `gracePeriod` 2, `startingLives` 10; Meter: `enemySpeed` 0.5, `gracePeriod` 10) and `typewizard.local.save` (Streak 9 for a completion, 14 for a Grow then a Typo), and records every frame from inside the page: it wraps `WebGL2RenderingContext.prototype.drawArraysInstanced` and, right after the game's own draw, reads the hook state and pixels with `readPixels` (Player centre, a background pixel, the meter row, the label rectangle). That gives per-frame evidence for the 0.1 to 0.3 s animations without any timing window.

### Cursor

`GameState.cursor :: Maybe CursorAnim` (`Game.Cursor`) is one more start-time record, on the Camera's clock (`lastTime`): `cuEnemy` (the Focused Enemy's id), `cuStart` (when Focus on it began, up to one frame early like the Camera's) and the four Cursor settings as they were then. After every input `step` keeps it in step with the Focus: Focus on an Enemy other than the record's makes a new record, no Focus clears it (Kill, Tab, Round end), and the same Enemy keeps it, so more letters, a Typo and a Lock never restart it. Tab only ends Focus (it does not move it), so the next Focus, on any Enemy, starts a fresh record.

`Game.Scene.World.cursorNodes` evaluates it at `Frame.time` and draws six `Square`s (two brackets, each a bar plus two arms pointing at the Enemy) around the Enemy's current position, after all Words and before the kill animations. Constants in `Game.Layout`: bar height `enemySize + 0.5`, rest half-gap `enemySize / 2 + 0.25` (bar centre line to the Enemy's centre), arm length 0.25, thickness 0.1. `cursorScaleAt t record` is the factor on the half-gap only (sizes do not scale): from the record's `cursorSnapScale` closing to 1 over its `cursorSnapTime` with `1 - (1 - p)^2`, then `1 + cursorPulseAmount * sin (2 pi s / cursorPulsePeriod)` with `s` the time since the snap ended (continuous at the join). Colour is `letterTypedColour` while Focused and `letterLockColour` while Locked. A dying Enemy has no Focus, so it is drawn without a Cursor. The brackets reach 0.75 below the Enemy's centre and the top of the Word's text is 0.8 below it (see "Draw Order"), so they never cross the Focused Word, during the snap-in and the pulse included (only the gap animates). They are above every Word, so they can cross another Enemy's.

The four Animation settings are `cursorSnapTime` 0.15 (0 to 60), `cursorSnapScale` 2.5 (0 to 100), `cursorPulseAmount` 0.06 (0 to 10) and `cursorPulsePeriod` 0.8 (0.01 to 60); there are 27 numbers and 14 colours in all. The hook (`?hook`) gained `cursor`: `{enemy, start, scale}` (scale evaluated at `lastTime`) or `null`. Tests: `common/test/CursorTests.hs`.

### Measuring the JS boundary (dev only)

Open the Game page with `?bench` in the URL (for example `http://localhost:8765/type-wizard/?bench`; the page is a single page, so the query is only read, not routed). After a few seconds read `window.TypeWizardBench` (100,000 JS FFI calls from Haskell, 100,000 JS-to-Haskell `wrapper sync` calls, 1,000 jsaddle calls, in milliseconds) and, from `TypeWizardRenderer.stats`, `callbackMs / frames` (the whole per-frame Haskell callback: pull, flatten, pack and the draw call) and `drawMs / frames` (the JS side of the draw call). Without `?bench` no timing is done. The code is `Frontend.Bench` and the `bench` flag in `renderer.js`.

## Settings and saved progress

Settings are a playtesting tool (ADR 0007, `.scratch/fun-mechanics/spec.md` section 17): only the local build has the Settings page and stores settings (see "Run"). The deployed build plays with the defaults.

`Game.Settings` is the interface: the `Settings` record (`Game.Settings.Record`) and a field table (`Game.Settings.Fields`: key, label, description, group, range; each default read from the record of defaults). The clamp, the resets, the differences from the defaults, the stored form, the defaults file and the Settings page all run from that table.

**Defaults file.** `common/defaults.json` holds every default, one value to a line in page order, and is the only place they are written. It is read while the game is compiled (`Game.Settings.DefaultsFile`, Template Haskell), so no build reads it at run time, and a file the game cannot use fails the build naming what is wrong: a missing or unknown key, a wrong type, a number outside its range, a colour that is not lower-case `#rrggbb`. To change a default, edit the file, or set the values on the Settings page, press "Copy defaults file", paste it over `common/defaults.json`, and commit. The game needs nothing else for a changed default. The tests do: those in `common/test` that rely on the old value (the "defaults match" rows of "settings" first of all) fail until they are given the new one. `DefaultsTests` and `BuildTests` state no default, so they pass whatever the file holds.

**Stored form.** Only the values that differ from the defaults, as one flat JSON object under `typewizard.local.settings` (`{}` when none does). So a changed default applies to every value that was not changed, with no version and no migration; a value that equals its default is dropped on the next write. On load an unknown key is ignored, a value of the wrong type keeps its default and a number out of range is clamped. What earlier builds stored under `typewizard.settings` is never read.

**The Settings page** (`Frontend.Settings`) starts with what differs from the defaults, each as "name: default → current" (`div.changes`, `li[data-change=key]`) with its own "Reset", or "All defaults". Then "Copy defaults file", which puts the whole file with the current values on the clipboard (browsers allow that on localhost and HTTPS only; otherwise the page shows the text to copy by hand), the six groups with their "Reset <group>", and "Reset all". A change applies to the Round in play (next section).

**Saved progress** (`Game.Save`, spec section 18) is separate from the settings, with its own version (now 2), under the build's save key (`typewizard.save`, or `typewizard.local.save`). It holds the Streak, the Bonus, the Bolts, the Hangar (per Upgrade, `MaxLife`, `GracePeriod`, `SlowerEnemies`, `MorePoints`: an owned entry `{rank, switchedOn}`, and an Upgrade not in the map has rank 0), the unlocked Comet kinds (`Shockwave`, `Freeze`, `Jackpot`), the Furthest Stage (`Maybe Int`, none before the first Round) and whether a Round was ever won. Only the Streak and Bonus are written so far (at each Kill and Typo); the later tickets write the rest, and "Reset progress" clears all of it. Stored as `{"version":2,"streak":..,"bonus":..,"bolts":..,"hangar":{"maxLife":{"rank":1,"on":true}},"comets":["freeze"],"furthestStage":null,"won":false}`. On load, a number is a non-negative whole number (negative or fractional is 0, huge is capped), a rank is 1 to `rankCeiling` (99; the maximum Hangar ranks are settings that cut what is above them), the Furthest Stage 1 to `stageCeiling` (18), and a missing or wrongly typed field is empty. To add an Upgrade or Comet kind, add the constructor and its key (`upgradeKey`, `cometKey`); the codec follows.

A **version 1** record (Total Points, Streak, Bonus) is migrated on load, in both builds on their own keys: Streak and Bonus kept, Total Points discarded, everything else empty; it is stored as version 2 at the next write. A record of a **newer version** is not read: `decodeSave` says `FromNewerBuild`, the page holds a `SaveSlot` with an empty save that is not writable (`slotText` gives nothing to store), so it plays but never writes the record, which stays as it was (the Start page carries `data-save-locked`). Garbage, a non-object or a missing or older version give the empty save. "Reset progress" on the Start page of both builds needs a second click ("Really reset?"), clears everything saved, leaves the settings alone, and is the one thing that overwrites a newer build's record.

`Frontend.Page` holds `Dynamic Settings` and a `Dynamic SaveSlot` (the `Save` and whether it may be stored) above the page switch, loads them once in the browser and writes them back on every change (`Frontend.Storage`; the deployed build neither reads nor writes settings). `static/src/js/storage.js` wraps every `localStorage` access in try/catch; with storage blocked the game uses defaults and in-memory state.

**To add a setting:** add the record field (`Game.Settings.Record`), its default in `common/defaults.json`, and one entry in `fieldTable` (`whole` or `real`: key, label, description, group, accessors, bounds; `colour`: key, label, description, accessors); no other code changes. A range is wide: it only stops values that would break the game.

**Descriptions** (`.scratch/calmer-view/spec.md` section 5, ADR 0005). Every field has one short sentence for the Player (`fieldDescription`), which the Settings page shows under its control as `p.setting-description`, small and in a muted colour mixed from the system's text and background colours, so it follows the light and dark schemes. It is an argument of each entry, so a field without one does not compile; the "description" rows of "settings" in `common/test/Main.hs` fail on an empty one, one that is not a single sentence of at most 125 characters, one repeated from another field, or one that names a stored key. No test can tell whether a sentence is true: a change to what a value does has to change its sentence too. Group headings and buttons have none.

Tests: `common/test/LiveSettingsTests.hs` (changes during a Round and the panel's pause), `common/test/DefaultsTests.hs` (the file, the stored form, the differences, the ranges), `common/test/BuildTests.hs` (what each build reads and writes) and "settings" in `common/test/Main.hs`.

### Changing settings during a Round

`Game.State.step` is handed the settings in force with every input, and from `Start` on the state holds them (`liveSettings`). A change applies the next time a value is read, and nothing already made is rebuilt (`.scratch/fun-mechanics/spec.md` section 17):

| Setting | A change takes hold |
|---|---|
| Enemy speed, Longest tick | at the next Tick |
| Colours, Word plate opacity | at the next frame, on everything shown (a Shot, Plus Sign or Streak Meter animation already out keeps its place on the Shot ramp, in the ramp colours in force) |
| World height | at the next frame (the view, and which Words are Visible; the HUD keeps its own size); Enemies stay where they are and a Camera slide already made keeps its target; new spawns and slides use it |
| Camera time constant, inset, follow, Player margin | when the Camera is next given somewhere to go (a change of Focus); follow also at the next spawn |
| Cursor settings | when Focus next begins |
| Shot and Plus Sign settings | at the next Kill |
| Grace Period | at the next Hit; one running keeps its length |
| Streak group size | the Bonus and the Streak Meter at rest at once; Points from the next Kill |
| Spawn intervals, Extra spawn distance, Enemies per Stage, Last Stage | from the next spawn |
| Starting Lives, First Stage | at the next Round |

A wait before a spawn that a change makes no longer than the time already waited (either interval, or a count that moves the ramp or starts a new Stage) spawns one Enemy on the next Tick that runs, and the following one waits in full: there is no burst of overdue Enemies. Nothing spawned or counted is redone: a Stage that a lower count has filled gives way to the next at the next spawn, a higher count lets the current Stage go on, and no Round goes back a Stage, so with the Last Stage lowered below the current one the Round stays where it is. `LiveSettingsTests` holds each row, and fails if a setting is in none of its lists.

### The settings panel

In the local build the Game page has a "Settings" button beside "Menu". It opens the Settings page as a panel down the right side (`div.settings-panel[data-settings-panel]`, `Frontend.Settings.settingsPanel`), with a "Close settings" button, the field staying in view. The deployed build has neither.

Opening it sends `SettingsPanel True` to `step`, which pauses a Running Round (as blur does: Ticks move only `lastTime`) and keeps `Key`, `Tab` and `Click` from resuming it. While the panel is in the page, `keys.js` reports no key and no press and prevents no default, so Tab and typing work in the fields (window `blur` and `focus` are still reported). Enter, Escape and the Round Summary's buttons do nothing, and the Paused overlay is hidden. "Menu" still leaves the page, which abandons the Round. Only "Close settings" closes the panel; neither that click nor a key that presses the button reaches the game, so the Round stays paused ("Paused, click or press any key to resume"), and the next key or click resumes it and is swallowed. In `Over` nothing pauses, and Enter plays again once the panel is closed.

## Pages

`Frontend.Page` holds a `Dynamic Page` (`Start | Game`, and `Settings` in the local build) above the page switch. There is no URL routing: `FrontendRoute` has one constructor, there is one exported `index.html`, and the address bar never changes. Each page is a `<section data-page="start|game|settings">` with an `<h1>` title. The Game page's section is pinned to the top over a full-window canvas (`Frontend.Game`), with the Menu control top-centre (in the local build the Settings button beside it, see "The settings panel").

## Word list

`frontend/words/words.txt` is embedded with `file-embed`. Three rules, each learned from a failed build (spec section 10):

1. The file is tracked by git and is not under `frontend/data/` (gitignored).
2. `frontend/frontend.cabal` has `extra-source-files: words/words.txt`.
3. `Frontend.Words` uses `makeRelativeToProject "words/words.txt" >>= embedFile`, and `file-embed` and `bytestring` are in the library's main `build-depends`.

The Start page shows `Words: N`, the line count of the embedded file.

The file is generated: real English words (SCOWL version 2, size 35, US spelling), `[a-z]{3,14}` (3 to 14 letters), sorted by length, with offensive words filtered out at every length. `frontend/words/SOURCES.md` names the sources, their pinned revisions, the filters and the licences; SCOWL's `Copyright` is beside it.

```
tools/make-words.sh    # rebuild words.txt and Copyright (needs the network, git, python3, sqlite3)
tools/check-words.sh   # check the committed list; no network
```

A Round draws only the lengths its Stages ask for, 3 to 8 (see "Spawning"); no Enemy carries a longer Word yet. `check-words.sh` prints the count of each length and fails on a length with no Word.

The game build runs neither and needs no network. To exclude a word, add it to `frontend/words/exclude.txt` (exact words: list each form) and run `tools/make-words.sh`, which fails, leaving `words.txt` as it was, if the list breaks a rule `check-words.sh` knows.

## Deploy (GitHub Pages sub-path)

The site is served from `https://<owner>.github.io/<repo>/`. `.github/workflows/deploy.yml` (on push to `main`, or manually) runs `nix build -L` (the deployed build; the local one is never published), then:

```
tools/export-site.sh result site "/<repo>/"
```

which runs the built backend once, saves its page as `site/index.html`, copies the asset folders out of the Nix store as plain files (`site/static`, `site/ghcjs`), and rewrites two things so the page works under the sub-path: `<base href="/">` becomes `<base href="/<repo>/">`, and the absolute `"/ghcjs/` links become relative `"ghcjs/`. The script fails if Obelisk stops emitting those strings. The workflow passes the repository name as the base, so nothing is hard-coded. `site/` is then pushed to the `gh-pages` branch.

The router needs no change: any path that matches no route decodes to the one frontend route, so `/<repo>/` loads the app.

Enable it once in the repository settings: Pages, source "Deploy from a branch", branch `gh-pages`. Pushing, enabling Pages and workflow runs are the owner's.

Check a deploy locally by serving the exported folder from a sub-directory:

```
tools/export-site.sh result site /type-wizard/
mkdir -p /tmp/pages && rm -rf /tmp/pages/type-wizard && cp -R site /tmp/pages/type-wizard
python3 -m http.server 8765 --directory /tmp/pages
# open http://localhost:8765/type-wizard/
```

The local build exports the same way, so a check can serve both from one origin, for example `tools/export-site.sh result-local site-local /local/` copied beside the first.
