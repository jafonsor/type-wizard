# Spec: Sound

Status: ready-for-human (to be sliced by `/to-tickets`)

Sources: the five resolved tickets in `issues/` (each holds the reasoning), the research in `research/02-web-audio-facts.md`, and the prototype `prototype/palette.html` (throwaway; its `source` strings are the exact reference for the recipes below). Terms are those of `GLOSSARY.md`; **Impact** is a Shot landing on its Enemy (the glossary's **Hit** is an Enemy reaching the Player).

## Goal

Type Wizard makes a typing sound per key press, a sound for every game event, and has a player-facing **Settings menu** to control them. Everything is synthesised at runtime with Web Audio; no audio files ship. Music is a separate, later effort (the Settings menu leaves a free row for it).

## Out of scope

- Music (tracks, loops, music volume slider and toggle).
- Recorded or generated audio files.
- An in-Round mute or a speaker icon by the Menu control (a later idea).

## 1. Settings menu

- The start-page word `settings` opens the canvas **Settings menu** in both builds (deployed and local). The local build's web **Settings page** moves to a new start-page word `tuning` (local only). ADR 0007 still holds for the web page.
- Hint line on the start page: "Type play, hangar or settings" (deployed), "... settings or tuning" (local).
- No entry during a Round or the Break; Escape (which abandons the Round) then `settings`.
- Shape: a plain list (not a ring) like the Hangar's frame, 22 units wide, scaled through `menuScale` so it reads at 600x400; `back` and Escape return to the start page. Follows README "Typed menus".
- Rows, with first letters distinct (s, l, q, t, b):
  - **Sound**: master on/off, word `sound`.
  - **Effects**: volume bar of 10 steps (0 to 10, default 10), words `louder` and `quieter` move one step per word typed; click or drag on the bar sets the step. No arrow keys. At step 0 effects are silent and master stays on.
  - **Typing**: key-press sound on/off, word `typing`.
  - A free slot for a later Music row.
- On/off rows use the Hangar's track-and-knob switch; the word or a click flips it.
- Feedback: each volume step plays a sample Impact (ordinary); switching typing on plays one key click; switching master on plays a short chime (new recipe, e.g. the Bolt collected two-note); switching off is silent. Menu words make menu sounds as typed, unless typing sounds are off.
- Saving: master, effects step and typing flag go in the Save, written at once on each change like the Hangar's edits. A missing field reads as master on, effects 10, typing on, so the Save's version stays 2. "Reset progress" keeps them. A Save from a newer build is read-only: the menu works, nothing is stored.
- Defaults: all on, full volume. No "enable sound" screen: audio unlocks silently on the first key (typing `play` counts).

## 2. Pipeline

- `GameState` gets `soundOut :: [SoundEvent]` (kind, delay in seconds from now). `step` empties it at the start of every input and the rules append to it. Haskell always emits every event and never filters by player settings.
- The existing `performEvent_` on `updated gameState` reads it right after each step and fires one JS call per event in the same propagation as the key. The render pull never touches it; no sequence numbers. Replays, `Game.Staged` states and the hot reload do not call `step`, so they are silent.
- Delays are relative (JS needs no clock mapping). A Kill emits Shot fired (delay 0), then Impact and Enemy explosion with delay `kaShotDur` (the value that fixes `shotArrival`). Points collected and Bolt collected come at the Plus Signs' / nuts' arrival.
- Impact is a constructor per Enemy kind: ordinary, armour hit (Mini-boss/Boss Word that is not the last; emits no explosion), Mini-boss/Boss kill, Comet, Bolt Enemy, Power Enemy.
- One call: `TypeWizardAudio.play(code, param, delay)`. `code` is an Int (a `Bounded` `Enum` in Haskell, a table in `audio.js`), `param` a Double modulation value (Bonus-derived `p` for Shot fired, the Step for Charge step up, 0 otherwise), `delay` in seconds.
  - Wasm: `foreign import javascript unsafe` behind CPP, as `Frontend.Bench`.
  - Native dev build: the same function through jsaddle (`jsg "TypeWizardAudio" # "play"`), so `tools/dev.sh` is audible. `tools/check.sh` builds a no-op.
  - `static/src/js/audio.js` is added to the head lists of both `Frontend.hs` and `Dev.hs`.
- Key click: `keys.js` plays it itself in the same `keydown` that unlocks the context, before the callback into Haskell, for every letter key and Tab (menu words included), not for Escape, Enter or Space, whatever the game does with the key (Typo, Lock, swallowed wake-up key still click). Silent when typing sounds are off and while the web Settings page's panel is open.
- Settings reach JS through `TypeWizardAudio.configure(master, effectsStep, typing)`, called at load and on every change of the Save. JS holds the values; `keys.js` reads the typing flag.
- Unlock: one `AudioContext`, created lazily (or at load) with the default `interactive` latency hint; on every `keydown` in `keys.js`, if `ctx.state !== "running"` call `ctx.resume()` (covers `suspended` and `interrupted`). Escape and browser-reserved shortcuts do not unlock. One node chain per voice, fire-and-forget; one shared noise buffer with a random `offset` per voice. Volume changes use scheduled automation, never `param.value` mid-note. Whether Safari unlocks from `keydown` is unverified: check in Safari by hand (the smoke test is Chromium only).
- `audio.js` swallows every failure and never throws into the game.

## 3. Recipes

Layers are `osc(wave, f0 -> f1, dur, gain)` or `noise(filter, f0 -> f1, q, dur, gain)`; `+at` is a start offset in seconds. Envelope of every layer: 2 ms linear attack to the gain, then exponential decay with time constant `dur / 4`, source stopped at `1.5 * dur`. Jitter multiplies every frequency of a sound by a random factor within +-jitter and the gain within +-15% (only where jitter > 0).

### Picked (by ear, in the prototype)

| Sound | Layers | Jitter |
|---|---|---|
| Key press (typewriter) | noise bandpass 2500 q4 20 ms g.6; osc triangle 1200->600 15 ms g.3 | .08 |
| Shot fired (pew), p in 0..1 | osc square (600+900p)->140 90 ms g.22; osc sine (300+400p)->100 90 ms g.3 | .02 |
| Impact, ordinary (zip-hit) | osc square 1000->400 35 ms g.22; noise bandpass 1500->600 q2 40 ms g.4 | .05 |
| Impact, armour hit (ringing ping) | osc sine 1400->1350 180 ms g.4; noise highpass 3500 q.7 30 ms g.5 | .04 |
| Impact, Comet (whoosh-pop) | noise bandpass 3000->800 q1.5 120 ms g.5; osc sine 700->350 50 ms g.3 | .05 |
| Impact, Bolt Enemy (metal clink) | osc triangle 2100->2000 120 ms g.4; noise highpass 5000 20 ms g.3 | .03 |
| Impact, Power Enemy (magic trill) | osc sine 880 70 ms g.3; sine 1175 70 ms g.3 +.05; sine 1480 120 ms g.3 +.1 | .03 |
| Enemy explosion (noise sweep) | noise lowpass 2500->200 q.7 350 ms g.7 | .05 |
| Points collected (soft tick) | osc triangle 900 25 ms g.35 | .10 |
| Bolt collected (two-note) | osc triangle 988 60 ms g.4; triangle 1319 120 ms g.4 +.06 | .02 |
| Charge Step up, Step i = 0..19 (pentatonic pluck) | f = 147 * 2^((pent[i%5] + 12*floor(i/5))/12), pent = 0,2,4,7,9; osc sine f 100 ms g.4; osc triangle 2f 60 ms g.12, omitted when 2f > 1500 Hz | 0 |
| Upgrade bought (cash ding) | osc sine 2093 250 ms g.35; sine 3136 200 ms g.2; noise highpass 6000 30 ms g.3 | 0 |
| Cannot buy (double buzz) | osc square 110 70 ms g.25; square 110 90 ms g.25 +.1 | .02 |
| Typo (short buzz) | osc sawtooth 140->120 80 ms g.3 | .04 |
| Player Hit (alarm drop) | osc sawtooth 400->100 300 ms g.3; noise bandpass 1000->300 q1 150 ms g.3 | .03 |

### New (built from variants the user heard in the prototype; retuned by ear at the first playtest)

| Sound | Basis |
|---|---|
| Bonus lost | short falling slide under the Typo buzz |
| Life restored | upward arpeggio (the prototype's upgrade variant A) |
| Comet effect: Shockwave | Enemy explosion plus a low sweep |
| Comet effect: Freeze | glassy ring (Comet variant A) |
| Comet effect: Jackpot | coin ding (Bolt variant A) |
| Power picked up | the Power trill, then a second note by Power kind |
| Menu word confirmed | Points tick one octave up |
| Bomb fired | short rising chirp |
| Bomb fuse tick | tick |
| Bomb explosion | big boom (explosion variant B), scaled by range Step |
| Boss spawn | low alarm drop |
| Stage cleared / Break start | arpeggio |
| Round won | arpeggio and chord |
| Round lost | descending drop |
| Speed-up engage | short rising whoosh |

The new recipes are written in the same layer style into `audio.js`; the exact numbers are the implementer's first draft, tuned by the user's ear.

## 4. Modulation

- **Shot fired:** Haskell sends `p = Bonus / (Bonus + 30)` (0 at no Bonus, about 0.5 at 30, about 0.77 at 100, never above 1). A pure function next to the Bonus, with a test; 30 is a constant. A Typo clears the Bonus, so the pew drops to its low pitch at once.
- **Charge Step up:** one note per Step on a rise only (a fall is silent). A jump of several Steps plays only the highest Step's note. The Bomb Challenge's live range Steps use the same sound, one note per range Step gained.

## 5. Mix

- **Tiers.** 3 always plays: Player Hit, Typo, Boss spawn, Stage cleared, Round won and lost, Bomb fired, Bomb explosion. 2 normal: Shot fired, Impacts, Enemy explosion, Charge Step up, Comet and Power effects, Life restored, upgrade bought, cannot-buy error, menu confirmed, Break start, Speed-up engage, Bonus lost. 1 first to go: Points collected, Bolt collected, Bomb fuse ticks. The key click is outside the tiers and never dropped.
- **Voice cap.** 24 live sounds (one per event, not per layer), a constant in `audio.js`. When full, the oldest sound of the lowest tier is cut with a 10 ms fade; a tier 3 sound is never refused.
- **Rate limits (in JS).** Minimum gap of 40 ms per code (key click exempt, keeps its jitter). In one 100 ms window the 2nd explosion or Impact plays at 70% gain, the 3rd at 50%, later ones are dropped. Points collected: at most one tick per 40 ms, rising a semitone per tick within a burst, reset after 300 ms of quiet.
- **Loudness.** Family gains on the master bus (starting values, tuned by ear): key click 0.5, combat 1.0, pickups 0.6, hazards 1.0, progress and shop 0.9, menus 0.5. One `DynamicsCompressor` before the speakers as a safety limiter. The effects step (0 to 10) scales master gain linearly in tenths.
- **Blur, pause, Break, Speed-up.** While blurred or hidden JS ignores new `play` calls; sounds already started finish. A paused Round (blur, or the web Settings page's panel open) makes no game sounds (`step` emits none) and no key click. The Break and menus sound as normal. During a Speed-up effects play as normal, typing is ignored so no key click, and the rising whoosh plays once when Space engages, nothing on release.
- The key that wakes a paused Round is silent (no key click, since the Round is still paused when it arrives): this section wins over the "swallowed wake-up key still click" of section 2.
- Typo while Locked: further wrong letters repeat the Typo buzz at half gain.

## 6. Event table

| Event | Family | Tier | Moment | Param |
|---|---|---|---|---|
| Key press | typing | key | the `keydown`, from `keys.js` | none |
| Shot fired | combat | 2 | Kill, delay 0 | p |
| Impact: ordinary | combat | 2 | Kill, + `kaShotDur` | 0 |
| Impact: armour hit | combat | 2 | the Word, + flight | 0 |
| Impact: Mini-boss/Boss killed | combat | 2 | Kill, + flight (ping, with the explosion) | 0 |
| Impact: Comet | combat | 2 | Kill, + flight | 0 |
| Impact: Bolt Enemy | combat | 2 | Kill, + flight | 0 |
| Impact: Power Enemy | combat | 2 | Kill, + flight | 0 |
| Enemy explosion | combat | 2 | Kill (not an armour hit), + flight | 0 |
| Points collected | pickups | 1 | each Plus Sign's arrival | 0 |
| Bolt collected | pickups | 1 | each nut's arrival | 0 |
| Charge Step up | progress | 2 | the Step rises | Step |
| Typo (and Lock) | hazards | 3 | the wrong letter | 0 |
| Bonus lost | hazards | 2 | a Typo clears a Bonus above 0 | 0 |
| Player Hit | hazards | 3 | the Hit | 0 |
| Life restored | progress | 2 | a Life filled | 0 |
| Comet effect: Shockwave / Freeze / Jackpot | progress | 2 | at the Comet's Impact | 0 |
| Power picked up | progress | 2 | the Power Enemy's Impact, then a second note by kind | 0 |
| Upgrade bought | shop | 2 | the purchase's Shot arrives | 0 |
| Cannot buy | shop | 2 | a word typed that cannot be bought | 0 |
| Menu word confirmed | menus | 2 | a menu word completed | 0 |
| Bomb fired | progress | 3 | the Bomb is fired | 0 |
| Bomb fuse tick | progress | 1 | every 0.25 s while burning, faster as it burns | 0 |
| Bomb explosion | progress | 3 | the Bomb goes off | range Step |
| Boss spawn | progress | 3 | a Boss enters | 0 |
| Stage cleared / Break start | progress | 3 / 2 | the Break opens | 0 |
| Round won | progress | 3 | the final Boss's last Word | 0 |
| Round lost | progress | 3 | the last Life | 0 |
| Speed-up engage | progress | 2 | Space pressed | 0 |
| Settings menu samples | menus | 2 | a change in the Settings menu | 0 |

## 7. Tests

Without ears:
- Pure tests on `soundOut`: a scripted Kill gives Shot fired (0), Impact and Enemy explosion (`kaShotDur`); one step later `soundOut` is empty; a Typo gives its event; an armour hit gives no explosion; the Bonus-to-`p` function (0, 30, 100, never above 1); the event-code table is distinct and contiguous; the Save round-trips master, effects step and typing, and an old Save without them reads the defaults.
- Menu geometry tests for the Settings menu at narrow widths, as for other menus.
- Smoke (`tools/smoke.mjs`): `audio.js` counts calls per code and unknown codes in `window.TypeWizardAudio.stats`; after the script's kill, assert Shot fired, Impact and explosion above 0, unknown codes 0, no console errors.
- By ear (the user): the recipes, mix levels and shrillness of the top Charge Steps, at the first playtest. Check the voice cap with a Shockwave/Bomb on a busy screen.

## 8. Glossary and docs

`GLOSSARY.md` already has **Impact**, **Settings menu**, **Settings page** (uncommitted edits). README "Typed menus" and "Settings and saved progress" gain the Settings menu and the `tuning` word.

## Open (optional, decide at implementation)

- Whether the local Settings page (`tuning`) exposes sound tuning values (pitch ranges, gains) for playtesting. Default: no; edit constants in `audio.js`.
