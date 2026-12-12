# 03 Sound events pipeline

Type: grilling
Status: resolved
Blocked by: 02

## Question

How does a sound get from the pure game to the speakers?

`Game.State.step` is pure and the render pull reads a `GameState` once per frame. Decide with the user, reading the code (`Game.State`, `Game.KillAnim`, the Shot animation records, `Frontend.Game`'s pull, `Game.Scene`): how `step` records sound events (for example an event list on the state, cleared per frame, like the animation records), whether Impact is an event of the Shot's arrival time (the Shot is an animation, so who decides the moment it lands?), where events are drained and turned into JS calls, the FFI shape of `TypeWizardAudio` (one `play(name, params)` or per-family calls), how mute/volume/typing toggles reach it, and how replays and the hot reload dev build behave (no sound on replay). Also decide how the sound code is tested without ears (pure tests on the event list, a smoke check).

## Answer

Settled with the user (all six proposals accepted as written).

- **Reporting.** `GameState` gets `soundOut :: [SoundEvent]` (kind, delay in seconds from now). `step` empties it at the start of every input and the rules append to it. The existing `performEvent_` on `updated gameState` reads it right after each step and fires one JS call per event, in the same propagation as the key (no wait for a frame). The render pull never touches it, and there are no sequence numbers. Replays, `Game.Staged` states and the hot reload do not call `step`, so they are silent without extra code.
- **Timing.** Delays are relative, so JS needs no clock mapping (error at most one frame). A Kill emits Shot fired (delay 0), then Impact and Enemy explosion with delay `kaShotDur` (the value that fixes `shotArrival`, so a later setting change cannot move them). Impact is a constructor per Enemy kind: ordinary, armour hit (Mini-boss/Boss Word that is not the last, which emits no explosion), Mini-boss/Boss kill, Comet, Bolt Enemy, Power Enemy. Points collected and Bolt collected come at the Plus Signs' arrival at the counter.
- **The call.** One `TypeWizardAudio.play(code, param, delay)`: an Int code (a `Bounded` `Enum` in Haskell, a table in `audio.js`), a Double `param` for modulation (the Bonus for Shot fired, the Step for Charge step up, 0 otherwise), the delay. A wasm `foreign import javascript unsafe` behind CPP, as `Frontend.Bench`; the native dev build calls the same function through jsaddle (`jsg "TypeWizardAudio" # "play"`), so `tools/dev.sh` is audible; `tools/check.sh` builds a no-op. `audio.js` is added to the head lists of both `Frontend.hs` and `Dev.hs`. The maps from `param` to pitch and loudness live in JS (ticket Modulation and mix).
- **Key sound.** `keys.js` plays the key click itself in the same `keydown` that unlocks the context, before the callback into Haskell. It plays for every letter key and Tab (menu words included), not for Escape, Enter or Space, whatever the game does with the key (a Typo, a Lock or a swallowed wake-up key still clicks); the game's own sounds layer on top from `soundOut`. Silent when typing sounds are off and while the settings panel is open.
- **Settings.** `TypeWizardAudio.configure(master, effectsStep, typing)` is called at load and on every change of the app's Save. JS holds the values (master gain with scheduled automation; `keys.js` reads the typing flag). Haskell never filters by setting, so `soundOut` is the same whatever the player chose.
- **Tests.** Pure: a scripted Kill gives the expected kinds and delays, one step later `soundOut` is empty, a Typo gives its event; a table test (distinct, contiguous codes). Smoke: `audio.js` counts calls per code and unknown codes in `window.TypeWizardAudio.stats`; after the smoke script's kill it asserts Shot fired, Impact and explosion above 0, unknown 0 and no console errors. `audio.js` swallows every failure. Whether it sounds right is for the palette ticket and the user's ears.
