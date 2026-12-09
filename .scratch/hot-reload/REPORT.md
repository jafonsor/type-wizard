# Hot reload with state replay on the jsaddle dev build: prototype report

> **Deprecated numbers.** The timings below were measured when the dev loop and the gates
> were slower, and are kept as a record of the prototype. Use these commands now, they are
> faster:
>
> | Need | Command | Time |
> |---|---|---|
> | See a change, state kept | `direnv exec . tools/dev.sh <log-file>`, page http://localhost:3003/?hook | about 1 s per edit (this report) |
> | Compile (incremental, keeps the `.o` files) | `tools/check.sh` | a few seconds when little changed |
> | Compile and run the pure tests (the gate) | `tools/check.sh --test`, or `tools/gates.sh <name>` | 25 to 35 s warm (was 10 min with the nix gates; `-O1` tests run in 14 s, 108 s at `-O0`) |
> | Browser smoke check | `node tools/smoke.mjs [url]` | about 25 s |
>
> The "`ob-run` about 25 s", "fresh Chrome about 3.1 s" and "gates" comparisons below describe the
> old loop; `ob-run` is still the way to look at the wasm build, and the nix builds now run only in
> the GitHub Action.

Throwaway. Run: `direnv exec . tools/dev.sh $TMPDIR/dev.log`, open http://localhost:3003/?hook.
Driver: `node .scratch/hot-reload/swap.mjs N [play]` (env `WAIT` ms of play before editing, `MARK=1` makes a real edit to common/Game/Debug.hs).

## What was built
- `frontend/dev/Dev.hs`: jsaddle server started once (foreign-store slot 40), never restarted. `main` (re-run by ghcid) only
  publishes `(generation+1, app)` to a TVar (slot 41). Each page runs `pageLoop`: on a new generation it clears body and
  head additions and runs the new `runFrontend` in the same JS context. No page reload, so no blank-page race.
- `frontend/src/Frontend/DevHook.hs` (CPP stub on wasm): logs every merged `Input` as a `(Char, Text, Double)` tuple (base
  types only, safe across a reload that changes `Game.State`). On a swap the new network folds the log through the NEW
  `step` to get its initial state (`Game.hs`, before `foldDyn`). Pure fold, no event firing, so no ordering races.
  The seed is part of the logged `Start`, so the Round is identical.

## Results (headless Chrome, software GL, native -O0 ghci)
| | time |
|---|---|
| edit to first new frame, stateless swap | 0.9-1.4 s |
| edit to first new frame, with replay after 60 s play (~3,600 ticks) | avg 1.1 s, min 0.8, max 1.7 (20 edits) |
| replay cost | not measurable against rebuild noise (8 s play: 0.84 s; 60 s play: 0.96 s) |
| ghcid rebuild alone (handoff) | 0.5-0.9 s |
| fresh Chrome + page load + screenshot (handoff) | ~3.1 s |
| `ob-run` | ~25 s |

Correctness: after a no-op swap at 60 s only `lastTime` differs between before/after state() (live ticks). With a real
edit (`mark` field added to the debug summary) the new value shows at the same game moment (enemyCount 10 -> 11, Round
carried on). 30 consecutive swaps: no JS heap growth (4-13 MB), 27-30 fps kept, no page errors.

## Not reached the "<1 s" target on average
Rebuild (0.5-0.9 s) dominates; swap + replay add ~0.2-0.3 s. Median is about 1 s. Further gain would need a faster rebuild.

## Caveats / not done
- Replay uses the settings in force at build time for the whole log; settings changes mid-Round are not replayed.
- One page assumed (the log is global). Editing `Dev.hs` itself needs a ghcid restart. A cabal change needs one too.
- Time gap: the Round sees a ~1 s dt jump on the first live tick after a swap (not checked for side effects beyond state diff).
- ghc process RSS grew 1.48 -> 1.80 GB over 20 reloads (probably ghci itself, not checked).
- Wasm build, `tools/gates.sh`, `tools/check.sh` NOT run: the CPP stub and the `foreign-store` conditional dep are untested there.
- Frame rate vs wasm not compared. `tools/dev.sh`, AGENTS.md, README not updated.
