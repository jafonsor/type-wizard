# 02 Web Audio facts

Type: research
Status: resolved
Blocked by: none

## Question

What do the sound pipeline decisions depend on, from primary sources (W3C Web Audio spec, MDN, GHC wasm docs) and from this repo's own JS seam?

Find: (1) the autoplay/unlock rule in current Chrome, Firefox and Safari, and the right way to resume an `AudioContext` from the first key press; (2) the cost and limits of many short voices at once (oscillators, noise buffers, gain nodes; how many simultaneous voices are safe, how to reuse noise buffers, how to avoid clicks with envelopes via `linearRampToValueAtTime`/`setTargetAtTime`); (3) latency of key-press sounds with `AudioContext` (`latencyHint`, `baseLatency`, scheduling at `currentTime`); (4) behaviour on tab blur/hidden (context suspension) and `visibilitychange`; (5) how this repo calls JS from Haskell (`foreign import javascript`, `Frontend.Bench`, `static/src/js/storage.js`, `keys.js`) and how a JS file under `static/src/js` is loaded by the page, so an `audio.js` seam would fit.

Write findings to `.scratch/sound/research/02-web-audio-facts.md`. Cite the source for each fact; mark anything unverified.

## Answer

Findings: `.scratch/sound/research/02-web-audio-facts.md` (each fact cited, tagged verified or unverified).

- Unlock: a `keydown` (not Escape) is user activation; call `resume()` from the key handler whenever the context is not `running` (iOS has an `interrupted` state) and catch the promise. Safari unlocking from `keydown` alone is unverified.
- Voices: create one source node per voice, share one noise buffer with random offsets, use exactly one `AudioContext`. No documented safe voice count, so the cap must be found by experiment.
- Envelopes: `setValueAtTime`, `linearRampToValueAtTime`, `setTargetAtTime`, then `stop()` at about five time constants.
- Latency: the default `latencyHint` is right for key sounds; trigger the key sound from `keys.js` in the same `keydown` task, before the call into Haskell.
- Blur/hidden: the repo has no `visibilitychange` listener; ignore plays while `document.hidden` and re-check the unlock on becoming visible.
- Seam: `foreign import javascript unsafe` inside `#if defined(wasm32_HOST_ARCH)` with a native no-op; small Int event codes avoid string marshalling; load the script with one line in `frontendHead` (`frontend/src/Frontend.hs`) and one in `indexHtml` (`frontend/dev/Dev.hs`).
- Open, to settle by experiment: Safari unlock, polyphony cap, real latency, `start()` in the past, hidden-tab behaviour on desktop.
