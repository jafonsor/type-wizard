# 03 Sound events pipeline

Type: grilling
Status: open
Blocked by: 02

## Question

How does a sound get from the pure game to the speakers?

`Game.State.step` is pure and the render pull reads a `GameState` once per frame. Decide with the user, reading the code (`Game.State`, `Game.KillAnim`, the Shot animation records, `Frontend.Game`'s pull, `Game.Scene`): how `step` records sound events (for example an event list on the state, cleared per frame, like the animation records), whether Impact is an event of the Shot's arrival time (the Shot is an animation, so who decides the moment it lands?), where events are drained and turned into JS calls, the FFI shape of `TypeWizardAudio` (one `play(name, params)` or per-family calls), how mute/volume/typing toggles reach it, and how replays and the hot reload dev build behave (no sound on replay). Also decide how the sound code is tested without ears (pure tests on the event list, a smoke check).
