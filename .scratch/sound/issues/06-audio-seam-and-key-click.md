# 06: Audio seam and key click

**Status:** done
**Blocked by:** none

Spec: `../spec.md` (Spec sections 2 (Pipeline: the call, key click, unlock, settings reach JS) and 3 (Key press recipe).). Brief: `../common-brief.md`.

## Acceptance criteria

- [x] `static/src/js/audio.js` exists: one lazily created AudioContext, master gain with scheduled automation, one DynamicsCompressor, shared noise buffer, a recipe interpreter for the layer style of spec section 3, `play(code, param, delay)`, `configure(master, effectsStep, typing)`, `stats` (calls per code, unknown codes). Every failure is swallowed.
- [x] `keys.js` resumes the context when `state !== "running"` and plays the picked typewriter key click on every letter key and Tab, before the callback into Haskell; not on Escape, Enter or Space; silent when typing is off and while the web Settings page's panel is open.
- [x] `audio.js` is in the head lists of both `Frontend.hs` and `Dev.hs`; the Haskell side has the `Bounded` `Enum` code type and a `play` that is a wasm FFI behind CPP, jsaddle on the native dev build and a no-op in `tools/check.sh`'s build; a pure test that the codes are distinct and contiguous.
- [x] Typing `play` on `tools/dev.sh` clicks (stats show it); `node tools/smoke.mjs` passes and its `stats` check reads the key click count with unknown codes 0 and no console errors.

## Comments

The fourth criterion could not run: `Dev.hs` and `frontend.cabal` changed, so `tools/dev.sh` needs a restart (README), and the implementer was told not to stop it. `audio.js` was checked alone in headless Chrome (stats count 15 codes, key click honours the typing flag, unknown codes counted, no error). `node tools/smoke.mjs` has the new stats check; run it after the restart.


Closing commit: daf13f5 Audio seam and key click: audio.js, Frontend.Audio, key click from keys.js
Dev server restarted by the orchestrator; `node tools/smoke.mjs` passes against it (key clicks, unknown 0, no console errors).
