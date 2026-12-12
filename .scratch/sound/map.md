# Map: Sound

## Destination

A spec (`.scratch/sound/spec.md`) for **Sound** in Type Wizard, ready to hand to `/implement-spec`: a typing sound per key press, a sound for every game event, and a player-facing audio menu. Music is a separate, later effort.

## Notes

- Planning only: decisions, not code. The prototype ticket may write throwaway code under `.scratch/sound/`, never in the game.
- Read first: `GLOSSARY.md`, `.scratch/procedural-audio/research.md` (earlier research: offline-generated files; the user has since leaned to runtime Web Audio, see decisions), README "Typed menus", "Settings and saved progress", and the JS seam (`static/src/js/storage.js`, `keys.js`; wasm FFI `foreign import javascript` as in `frontend/src/Frontend/Bench.hs`).
- Settled with the user while charting (not tickets):
  - Scope is Sound only; Music is out of scope, but the audio menu must leave room for a music volume slider and toggle later.
  - Sounds are synthesised at runtime with Web Audio from a JS seam (`static/src/js/audio.js`), not shipped files; no asset or licence questions, and pitch/envelope modulation is free. The prototype ticket confirms the palette by ear.
  - Player controls (saved with the player's save, so they work in the deployed build, which has no Settings page): a **master** on/off for all sound, an **effects volume slider**, and an on/off for **typing sounds** (the key-press sound, which may annoy some players). Defaults all on, full volume; audio unlocks silently on the first key (typing `play` counts), no "enable sound" screen.
  - Sound families: typing, combat, pickups, Comets and Powers, Bomb, Round flow, menus. Each family gets a priority so busy moments don't become noise.
  - Events wanted: key press (keyboard-like); Shot fired (modulated by the Bonus it carries); **Impact** (a Shot landing on its Enemy) with a distinct sound per Enemy kind (ordinary, Mini-boss/Boss, Comet, Bolt Enemy, Power Enemy), where a Mini-boss/Boss Impact that does not kill is the "armour hit"; Enemy explosion; Points collected; Bolt collected; Charge Step up (modulated by the Step); Comet effect and hit; upgrade bought; upgrade typed but cannot be bought (error); and the extras: Typo/Lock, Player Hit, Life restored, Power picked up, Streak or Bonus lost, Bomb (fired, fuse, explosion), Stage cleared and Break start, Boss spawn, Round won and lost, menu word typed and confirmed, Speed-up.
- Vocabulary: the user's "hit" for a Shot landing on an Enemy is **Impact** here, because the glossary's **Hit** is an Enemy reaching the Player. Add **Impact** to `GLOSSARY.md` when a ticket settles it (the glossary has uncommitted edits from the user; touch it only then).
- Ticket files: `.scratch/sound/issues/NN-<slug>.md`, tracker per `docs/agents/issue-tracker.md`.

## Decisions so far

<!-- one line per resolved ticket -->

- [Web Audio facts](issues/02-web-audio-facts.md): unlock on `keydown` via `resume()`; one context, one node per voice; trigger key sounds from `keys.js`; Int event codes over the FFI; polyphony cap and Safari unlock to be settled by experiment ([findings](research/02-web-audio-facts.md)).

## Not yet specified

- The full event table (every event, its family, priority, trigger moment) once the palette and modulation are known; it graduates from the mix ticket.
- How the sound is verified without ears (pure tests on the event list; a smoke check that audio starts without console errors), and what the gates/smoke script cover.
- Whether the local build's Settings page gets sound tuning values (pitch ranges, gains) for playtesting.
- What happens to audio on window blur, on the Round's pause and on a Speed-up (muted, ducked, kept).
- Rollout slicing of the spec into tickets (that is `/to-tickets` work after the destination, not map work).

## Out of scope

- Music (tracks, loops, music volume slider and toggle): a separate effort after Sound.
- Shipping recorded or generated audio files.
