# 06: Points Counter rises as signs land

**What to build:** The HUD Points line goes up by one each time a Plus Sign reaches the Player, while the Points themselves still add up at the Kill.

**Source:** `.scratch/game-improvements/spec.md` (section 6, second half; Points Counter in the glossary)

**Blocked by:** 05 (one sign per Point, and the new flight timing)

**Status:** done

- [x] Displayed Points equal the true Round Points minus the number of Plus Signs not yet finished at the frame time, counting every sign as pending from the Kill until it ends, including before the Shot arrives
- [x] The value is computed in the Scene builder from the Kill records and the frame time, with no new state
- [x] The Streak count, Streak Meter, Bonus label, Total line and Round Summary stay immediate
- [x] At Round end the counter shows the true Round Points at once, even while signs are still flying
- [x] Tests cover the counter before the Shot arrives, mid-flight, after the last sign, with several Kills overlapping, and at Round end

## Comments

Criterion to mechanism (`common/src/Game/Scene.hs` `pointsCounter`; tests in `common/test/AnimationTests.hs`, "points counter" group, all reading the HUD text of the built Scene):

- True Round Points minus the signs not yet finished, pending from the Kill: `roundPoints` less the signs, over every record in `killAnims`, with `t < signEnd k p`. Tests: "from the Kill until the Shot arrives the line has not moved, though roundPoints has", "mid-flight, with every sign on its way, nothing has been added yet", "it rises by one exactly as each sign ends: not just before, already at its end".
- Computed in the builder, no new state: `pointsCounter` is private to `Game.Scene` and `hudNodes` calls it with `frame.time`; `GameState` is unchanged (the only edit to `Game.State` is a header comment). The tests build at frame times other than `lastTime`.
- Streak, Streak Meter, Bonus label, Total line and Round Summary immediate: none of them calls `pointsCounter`. Tests: "only the Points line is deferred: Total, Streak, Streak Meter and Bonus label are immediate" (HUD lines at the Kill; the Meter group is the same with the signs pending as with none), and the Round end test for Total and the Round Result.
- Round end: `pointsCounter` returns `roundPoints` in `Over`. Test: "at Round end the line is the true roundPoints at once, signs still flying; Total and Summary too" (the last Running state reads 0, the first Over state reads 2 with both signs still drawn).
- Covered times: before arrival, mid-flight, each landing, after the last sign (record held or expired), "several Kills overlapping: each sign of either Kill is pending until its own end", "a later Kill defers only its own Points; landed ones stay counted", Round end.

Mutation check: each of these was applied to the code on its own, `common-test` run, and the file restored. All went red: no deferral; `t <= signEnd`; pending only after the Shot arrives; a whole record landing at once; only the first record; only the latest record; no `Over` case; `lastTime` instead of the frame time; Streak, Total, Streak Meter and Bonus label, or Round Summary Points deferred too.

Gates: `nix build .#haskell-nix` (wasm and native, `Game.State` and `Game.Scene` recompiled, no `warning: [GHC` lines); `common-test` Cases: 408 Tried: 408 Errors: 0 Failures: 0; `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0. The 13 warnings in the test modules are the ones HEAD already had.

Decisions beyond the spec:

- No clamp at 0: a record only holds signs whose Points are already in `roundPoints` (both are added by the Kill and cleared by `Start`), so the value cannot go negative.
- The `?hook` JSON does not report the counter: `Game.Debug` summarises the state without a frame time, and the counter belongs to the builder. The hook's `roundPoints` stays the true value. The browser check reads the HUD from the drawn glyphs instead.
- The builder's clock does not pause, so the counter keeps rising while a Round is paused, as the signs keep flying.
- The 0.15 s sign stagger (a constant) means all of a Kill's Points land within 0.15 s, 1.27 to 1.42 s after the Kill at the default timings; with a large Bonus the line rises by several per frame. The glossary's "rises by one each time" holds per sign, not per frame, and does not mention the jump at Round end.

Browser verification: headless Chrome 1200x800 over CDP against the built backend (port 8791), `?hook`, save seeded with Streak 399 and Total 100. The HUD text was decoded from the glyph instances of each WebGL draw. Script: `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/bd9ced36-4edf-40a8-a1dc-9cad2029d634/scratchpad/driver/check06.mjs`; screenshots in `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/bd9ced36-4edf-40a8-a1dc-9cad2029d634/scratchpad/shots/`.

- Hand-set frame clock (default animation timings): "Streak 400" and "Points 0" at 0.01 s after the Kill; "Points 0" at 0.2, 0.7 and 1.2 s with 41 signs drawn; then 8, 12, 17, 24, 27, 29, 37 from 1.285 to 1.405 s, each plus the signs still drawn making 41; "Points 41" at 1.45 and 1.8 s. "Total 100" throughout. Viewed `climb-0-before-kill.png`, `climb-01-t0.010.png`, `climb-03-t0.700.png`, `climb-06-t1.305.png`, `climb-08-t1.345.png`, `climb-11-t1.405.png`, `climb-12-t1.450.png`.
- Real clock, every frame recorded: the first frame after the Kill reads "Streak 400" with "Points 0"; the line then reads 6, 11, 17, 21, 22, 25, 28, 32, 40, 41 from 1.267 to 1.417 s after that frame.
- Round end (1 starting Life, fly 2 s, hold 1 s, an Enemy about to Hit while another is killed): the last Running frame reads "Points 0" with 41 signs; the first Over frame, 0.3 s after the Kill, reads "Points 41", "Total 141", "Streak 400" with 41 signs still drawn, and the Round Summary shows 41 and 141; still so at 1.8 s with the signs in flight, and at 3.6 s after they are gone. Viewed `roundend-1-last-running.png`, `roundend-2-first-over.png`, `roundend-3-over-signs-flying.png`.
- No console errors, renderer errors 0.

**Code review (2026-11-25).** Declined: sharing the pending-signs comprehension between `Game.Scene.pointsCounter` and `Game.State.activePlusSigns`. They count different things (the hook's count starts at the Shot's arrival), and this ticket puts the counter in the builder.

**Superseded in part (2026-11-26, ticket 09).** The note above that all of a Kill's Points land within 0.15 s, 1.27 to 1.42 s after the Kill, no longer holds: the signs leave one by one, 0.08 s apart and squeezed into 1.5 s for a big Bonus, so at the default timings the line climbs from 1.27 s to at most 2.77 s after the Kill, and several rises per frame need a very large Bonus. The landing times in the browser verification above are those of the old random stagger. The counter's rule and its mechanism are unchanged.
