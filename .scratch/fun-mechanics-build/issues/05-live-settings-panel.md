# 05: Live settings panel

**What to build:** In the local build, a button on the game page opens the settings as a panel that pauses the Round. Changed values apply to the same Round.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 17)

**Blocked by:** 02 (Smaller state and scene modules), 04 (Settings in a local build only)

**Status:** done

- [x] Opening the panel pauses the Round with the field visible; after closing it, a key or click resumes
- [x] The panel is the same page as the one reached from the start page; keys typed into its fields never reach the game
- [x] Settings are no longer fixed at Round start: a new value applies the next time the game reads it, and nothing already created is rebuilt
- [x] Enemy speed, colours and view apply at once; spawn timing, counts and Word length from the next spawn; Shots and Plus Signs already out keep their values; Starting Lives from the next Round
- [x] A shorter time between spawns never releases a burst of overdue Enemies
- [x] The deployed build has neither the button nor the panel
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-01, from the build.

**What was built.** The settings are no longer fixed at Round start: `step` is handed the settings in force with every input and the state keeps them as `liveSettings` (it was `roundSettings`, a snapshot). In the local build the Game page has a "Settings" button beside "Menu" that opens the Settings page (`settingsPage`, the same widget) as a panel down the right side, with "Close settings". The new input `SettingsPanel Bool` pauses a Running Round like a blur and stops `Key`, `Tab` and `Click` resuming it while the panel is open. The key shim reports nothing but `blur` and `focus` while `[data-settings-panel]` is in the page, so Tab and typing work in its fields. The deployed build has neither the button nor the panel (`tools/check-builds.sh` now looks for four more strings: "Close settings", "settings-panel", "data-settings-panel", "data-settings-toggle").

### When each setting takes hold

Every place a setting is read, and the rule of spec section 17 it falls under. The test is in `common/test/LiveSettingsTests.hs` (group names in quotes); a test there changes the value in the middle of a Round and checks what changes and what does not, and the last one ("coverage") fails if a setting is in none of the lists, so a new setting has to be put under a rule.

| Setting | Read by | A change takes hold | Test |
|---|---|---|---|
| `enemySpeed` | `Game.Enemy.advance`, every Tick | at the next Tick; where Enemies are does not jump | "at once: movement and time" |
| `maxTickDt` | `tick`, every Tick | at the next Tick; time already counted stays | "at once: movement and time" |
| the 15 Colours settings (six Stage colours, Player, Background, Word plate opacity, Dot grid, three letter colours, Shot ramp start and end) | `Game.Scene.*`, every frame | at the next frame, on everything shown (the dying square, a Shot and Plus Signs in flight, the meter, the HUD); shapes, places and the state are unchanged; also while paused | "at once: colours" (every Colours field: repaints, `shapes` equal, state equal) |
| `worldHeight`: view | `buildScene`, `Hud`, hit flash, `wordVisible` | at the next frame and key; HUD at the new edges; Enemies and a held Camera slide unchanged; which Words are Visible follows | "view and Camera" (3 rows) |
| `worldHeight`, `cameraFollow`, `spawnRadius`: spawn place | `spawnDistance` | from the next spawn; Enemies already out are not moved | "from the next spawn" (spawn place row) |
| `cameraTimeConstant`, `cameraInset`, `playerMargin`, `cameraFollow`, `worldHeight`: slide | `cameraTarget`, `retarget` | when the Camera is next given somewhere to go (Focus begins, Kill, Tab, Round end); a slide already running keeps its target and time constant | "view and Camera" (running slide kept; next slide reads each one) |
| `cursorSnapTime`, `cursorSnapScale`, `cursorPulseAmount`, `cursorPulsePeriod` | `followFocus`, when a Cursor record is made | at the next Focus; the Cursor on show keeps its four values (now in the record) | "the Cursor" |
| `shotDuration`, `plusFlyDuration`, `plusHold`, `plusStagger`, `plusStaggerMax`, `plusSpreadRadius` | `newKillAnim`, at a Kill | at the next Kill; Shots and Plus Signs already out are identical in every frame | "Shots and Plus Signs" |
| `streakGroupSize` | `onKill` (Points), `streakBonus`, `meterFill`, `progressSave`; `rampColour` | Points from the next Kill; the Bonus and the Meter at rest at once; a Meter animation and a Shot or Plus Sign already out keep their group size (now `maGroup`, `mvGroup`, `kaGroup`) | "streakGroupSize" |
| `gracePeriod` | `resolveHit`, `graceActive` | at the next Hit (also the re-Hit at the scheduled end of a Grace); one running keeps its length (new `graceLength`) | "gracePeriod" |
| `intervalStart`, `intervalEnd`, `enemiesPerStage`, `lastStage` | `spawnInterval`, `nextStage`, `spawnOne` | from the next spawn; nothing counted or spawned is redone (see below); a shorter wait never bursts | "from the next spawn", "no burst" |
| `startingLives` | `startRound` only (new `maxLives` for the HUD's squares) | next Round; the running Round's Lives, maximum and HUD are unchanged, raised or lowered | "next Round" |
| `firstStage` (today's stand-in for the Starting Stage) | `startRound` only | next Round | "next Round" |

`Game.Scene.Hud` used to derive the number of Lives squares from the settings snapshot; it now uses `maxLives`, the Lives the Round started with.

### No burst

The wait before a spawn is worked out every Tick from the settings in force. After a change that makes it no longer than the time already waited (a shorter `intervalStart` or `intervalEnd`, a lower or higher `enemiesPerStage` that moves the ramp, a higher `lastStage` that starts a Stage with its shorter first wait), the next Tick that runs makes one Enemy due, and the one after waits a full wait, as after an owed spawn (`Game.State.Spawn.waitedAfter`; the time beyond the new wait is dropped). With unchanged settings this changes nothing (a spawn is made as soon as its wait is over; only the first and an owed spawn are ever past it, and both restart the wait), so no seed gives a different Round. It is applied only on a Tick that runs, not at each edit, so values passed through while typing in a field with the Round paused (a 0 on the way to 0.5) do nothing, however long the panel stays open. Tests: "no burst" (each way the wait can shorten, an Enemy a Tick still longer than the new wait, a long pause with 0, 0.1 and 1 typed, a 0 typed on the way to a longer wait).

### Choices where "the next time the game reads it" is ambiguous

Each takes the reading that rebuilds nothing already created.

1. A Grace Period already running keeps the length it started with (`graceLength`, written at the Hit). A shorter or longer setting applies to the next Hit.
2. A Camera slide already running keeps its target and time constant. The held target is not recomputed for a new view height, inset, margin or follow; the next retarget (a change of Focus) uses them. A view height that shrinks while a slide is held can leave the Word, or even the Player, off screen until the Focus ends (the same as a resized window today; the Player is not pulled back).
3. A Cursor on show keeps its four values (they are in the record); the next Focus uses the new ones.
4. A Streak Meter animation in progress and a Shot or Plus Sign already out keep their group size, so their place on the colour ramp stays; the two ramp colours themselves are colours and follow at once.
5. Lowering `lastStage` below the Stage the Round is in: the Round stays in its Stage and climbs no further (never goes back a Stage, nothing counted is redone). The `lastStage` sentence was changed to say so ("it never goes back down"). Raising it lets a Stage that is already full give way at the next spawn.
6. Lowering `enemiesPerStage` below what a Stage has already had: that Stage is full, so the next spawn opens the next Stage, whose own count starts at 0. Raising it lets the current Stage go on; a Stage that has already given way is not reopened.
7. Raising `firstStage` above `lastStage` raises `lastStage` (the settings' own cross-field rule), which then applies from the next spawn like any `lastStage`; `firstStage` itself waits for the next Round.
8. Records keep their durations even when the Round is paused with the panel open (their clock never pauses, as for a blur), so a record shorter than the time the panel is open is gone when it closes.
9. The Streak and Bonus saved in the browser follow the group size only on the next Kill or Typo (as when the setting changed between sessions).

### The panel's rules

- While open: the Round is paused (Ticks move only `lastTime`), no key (letters, Tab, Enter, Space, Escape, `/`, `'`), no click on the field, the panel, or a focused button, and no press on the Settings button reaches the game or resumes it; the Paused overlay is not shown. Window `blur` and `focus` are followed. Opening on a Round already paused by blur, and closing it, leaves it paused.
- Closing: only the "Close settings" button closes it. The click, or Enter or Space on the focused button, is seen by the shim before the panel leaves the page, so it is not reported; the Round stays paused ("Paused, click or press any key to resume"). The next key or click resumes it and is swallowed.
- The Round Summary (Over): keys typed in the panel do not restart or leave; its "Play again" and "Back to start" buttons do nothing while the panel is open; opening the panel does not pause an Over Round. After closing, Enter plays again. A `Start` that arrives while the panel is open starts a paused Round (pure rule; the page cannot send one).
- Escape while open does nothing (it does not close the panel and does not leave). "Menu" is a page control and still leaves, which abandons the Round.

### Open questions for the owner

1. Escape while the panel is open does nothing. Should it close the panel? (It must not leave the page.)
2. Should "Menu" be disabled while the panel is open, so that a click cannot abandon the Round by accident? It still works, as the plan says nothing.
3. Should a click outside the panel (on the field) close it? Today only "Close settings" does.
4. Lowering the Last Stage below the current Stage keeps the Round in its Stage (choice 5). Ticket 10 replaces these three settings; should the new Starting Stage and the 18-Stage table keep "never goes back" when a table row changes mid-Round?
5. A view height that shrinks mid-Focus can leave the Player off screen until the Focus ends (choice 2). Acceptable, or should the held slide be clamped each frame?

### Descriptions (ADR 0005)

Two sentences were false after this change and were rewritten:
- Last Stage: "The highest Stage a Round reaches; ..." became "The Stage a Round climbs no further than (it never goes back down); it cannot be lower than the First Stage." (a Round can now be above a lowered Last Stage).
- Player margin: "A Camera slide never brings the Player closer to a screen edge than this, ..." became "When Focus begins, the Camera never slides the Player closer to an edge than this, even if the Word stays off screen." (a held slide is not recomputed).

The README's "A value applies from the next Start" and the "snapshot" wording in the README and module headers were replaced; the README has a table of when each setting takes hold, and a section on the panel.

### Tests and checks

Test audit: `step` was temporarily made to fail whenever it was handed settings other than the ones in force, to find tests that leaned on the snapshot. Five did and were rewritten (the first Enemy, Enemy speed, startingLives, the stagger delays, the Visible-Word height); the others that use `killClosest` differ only by its deliberately huge view height.

Browser (headless Chrome, 1200x800, `?hook`, both builds exported under one origin, `check.mjs` in the scratch folder), local build seeded with 30 s intervals, 5 Lives, Plus Signs flying 12 s and Grace 4 s: a Kill, then the panel opened with an Enemy on the field and 9 s waited; frozen for 1.5 s; letters, Tab, Enter, Space, slash, quote and Escape typed in a field, with nothing focused, after a click on the field and on the panel and with "Close settings" focused: no change in the game's counters (`TypeWizardKeys.stats.sent` and `events` included), the Round still on the game page; Enemy speed 3, intervals 2, Starting Lives 9, Plus Sign fly 1, view 40 and three colours changed with the panel open: the field repainted and re-zoomed while paused, the HUD kept five squares; closing by click, by Enter and by Space left it paused; a held mouse on "Settings" while paused resumed nothing; after the next key (swallowed) one Enemy at once, then every 2 s of Round time, and Enemies at 3 units/s; the Kill after took 1.27 s of Plus Signs where the first took 12.27 s; a Hit, then Grace set to 0.2 with the panel open: 3.967 s left before and after; in the Round Summary keys, Play again and Back to start with the panel open did nothing, and Enter after closing started a Round of 7 Lives (the new Starting Lives); the Settings page from the Start page showed the same values; the deployed build showed only "Menu", no panel, the default 3 Lives, and blur, click, key, typing and Escape worked as before. 62 checks, no console errors. Not verified: the native colour picker (set by script, as its `input` event), touch input, other browsers.

### Review, 2026-12-01

- Gates rerun on both builds and both suites: 640 and 36 cases, no failures; forced rebuild with no warnings in our modules; `tools/check-builds.sh` passes.
- Four rules broken at once (a shorter wait releasing a burst, a click resuming while the panel is open, a Grace Period taking the live setting, the HUD's Lives following the live Starting Lives) gave 10 failures in the tests meant to catch them.
- Browser, both builds exported under one origin: the agent's 61 checks rerun on those builds all pass, and the screenshots with the panel open were looked at.
- Open for the owner (see the questions above): Escape and Menu while the panel is open, whether clicking the field closes it, and "never goes back" when an 18-Stage table row changes mid-Round.
