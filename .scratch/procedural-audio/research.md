# Procedural audio for Type Wizard: research

Date: 2026-11-24. Scope (revised by the user): generators run **offline** (dev machine or build step) and the app just plays **static files** (wav/ogg/mp3). Browser/wasm compatibility of the generator is NOT a criterion. Runtime synthesis is a brief secondary section.

Sources are primary (project READMEs/repos, official docs, W3C spec, first-party terms). Many GitHub pages were read through a summarising fetcher that often could not see release dates or LICENSE file bodies; those gaps are marked **unverified**. No sound was listened to; nothing here was run.

## Repo facts (local)

- `flake.nix` builds with Obelisk/haskell.nix (`packages.haskell-nix = serverExe.wasm`) and exposes `devShells.default`. Extra tools (sox, ffmpeg, csound...) would be added to that dev shell, or run ad hoc. nixpkgs availability of each tool was **not verified** here.
- `static/src/{css,html,icons,images,js}` exists; `static/src/js/storage.js` sets `window.TypeWizardStorage` (the JS-seam convention). `static/generated/` also exists (contents not inspected).
- Machine at time of research: `ffmpeg` and `python3` present (/opt/homebrew/bin); `sox`, `csound`, `sclang` not installed.

## Comparison (offline-first weighting)

| Option | Agent-drivable from CLI/script | Headless render to file | Determinism | SFX / music range | Licence (tool) / output | Maintenance |
|---|---|---|---|---|---|---|
| **Python + numpy/scipy** (write samples, `scipy.io.wavfile.write`) | Excellent: plain code, full control | Native | Fully deterministic (seed RNG) | Anything you code; SFX good, music = DIY sequencer | scipy doc: [wavfile.write](https://docs.scipy.org/doc/scipy/reference/generated/scipy.io.wavfile.write.html); tool licences unverified; output is yours | Mature |
| **sox `synth`** | Excellent: one-line CLI | `sox -n out.wav synth ...` | Deterministic except noise (seed unverified) | Tones, sweeps, noise, simple SFX; no music | Licence unverified (docs page did not state it) | Old, stable |
| **ffmpeg lavfi** (`sine`, `anoisesrc`, `aevalsrc`, `afade`) | Good: CLI | Native | Deterministic for tones; noise seed option (unverified) | Basic SFX; also the converter (wav->ogg/mp3) | Licence unverified from fetched pages | Very active |
| **Csound** | Excellent: text `.csd`, `csound -o out.wav` | Native | Deterministic by design (RNG seeding unverified) | Wide: SFX and full music | LGPL-2.1+ ([repo](https://github.com/csound/csound)); output: unverified, no output claim found | Active (develop = 7.0.0 beta; release dates unverified) |
| **SuperCollider NRT** | Good: sclang script `Score.recordNRT` | Native, faster than realtime | Deterministic given same score; unverified for RNG | Very wide, SFX and music | GPL-3.0 ([repo](https://github.com/supercollider/supercollider)); output licensing unverified | Active |
| **Faust** | Good: text DSP; compile to CLI/other targets | Via architecture files; offline-wav tooling not confirmed in docs read | Deterministic | DSP/instruments/effects; sequencing is DIY | Compiler LGPL, which "doesn't apply to the code generated"; output depends on input libs' licences ([FAQ](https://faustdoc.grame.fr/manual/faq/)) | Active |
| **ChucK** | OK: text, `chuck` CLI | File output not confirmed from README | Deterministic by design (unverified) | SFX and music | MIT or GPL-2+, dual ([repo](https://github.com/ccrma/chuck)) | Active |
| **Pure Data / pyo** | pyo: Python API; Pd: patch files are awkward for agents | pyo offline server not confirmed from README | - | - | pyo: LGPL-3.0 ([repo](https://github.com/belangeo/pyo)) | unverified |
| **ZzFX / jsfxr / sfxr** (retro SFX params) | Excellent: sound = array of numbers | Browser/JS; wav export via designer or MCP wrapper | ZzFX: `Math.random` used once, scaled by `randomness` param, so set it to 0 for repeatability | Retro SFX only (ZzFXM adds tiny music) | ZzFX MIT; jsfxr Apache-2.0; sfxr licence not stated on page | ZzFX: active repo, 489 commits; jsfxr: old (tested on Firefox 14) |
| **Tone.js** | Code, but it is a Web Audio library | Needs browser/Offline context | Deterministic when offline-rendered (unverified) | Synths, sequencing, effects (music-capable) | MIT; package.json v15.5.73 | Active |
| **Strudel** | Text patterns | Browser-oriented; WAV render not documented in README | - | Music/loops | **AGPL-3.0**, sample banks licensed separately | Active |
| **AI models** (Stable Audio Open, AudioGen, ElevenLabs) | Prompt-driven; the agent cannot predict output | Native (local/API) | Non-deterministic or seed-dependent | Realistic sounds, weak at precise retro UI blips | See section below: restrictive | Varies |

## Per-option notes

### Python (numpy/scipy) -- most agent-friendly generic option
- `scipy.io.wavfile.write(filename, rate, data)` takes a 1-D/2-D numpy array; float32 in [-1, 1], int16 etc. supported. Source: https://docs.scipy.org/doc/scipy/reference/generated/scipy.io.wavfile.write.html
- Agent writes a script per sound (oscillators, ADSR, filters, noise with a fixed seed), then renders. Verification is trivial in the same script (see Verification). Python is already on the machine. Licence of numpy/scipy: unverified here (known to be permissive, but not checked against a primary source).

### sox / ffmpeg (one-liners)
- sox `synth`: "fixed or swept frequency audio tones with various wave shapes" and noise; types "sine, square, triangle, sawtooth, trapezium, exp, [white]noise, pinknoise, brownnoise". It outputs at max volume, so follow with `gain`. `-n` is a null file usable as infinite silent input; the default rate is 48 kHz. `stat` prints time/frequency statistics. Source: https://linux.die.net/man/1/sox (a mirror of the man page; the upstream site https://sox.sourceforge.net/sox.html was the first target but its content was not retrievable in a usable form).
- ffmpeg: `afade` ("Apply fade-in/out effect to input audio") and `aeval` (flagged "slow") confirmed at https://ffmpeg.org/ffmpeg-filters.html. The source filters `sine`, `anoisesrc`, `aevalsrc` and the analysis filters `astats`/`volumedetect` exist in that doc but I did not retrieve their text: **unverified here**.
- Good for simple ticks/clicks; poor for music. ffmpeg's real value here is conversion (below).

### Csound -- best "text score in, wav out" synth
- Text `.csd` files; renders with `-o FILE`, `-W` for WAV, `-d` suppress displays. Source: https://csound.com/docs/manual/CommandFlagsCategory.html
- LGPL-2.1-or-later: https://github.com/csound/csound. Output licensing statement not found.
- LLM familiarity with Csound orchestra syntax is plausible but unverified; expect more iteration than Python.

### SuperCollider NRT
- `Score.recordNRT` renders to a file with `headerFormat` ("wav") and `sampleFormat` ("int16"); runs scsynth with `-N`, "as fast as the workload allows". Source: https://doc.sccode.org/Guides/Non-Realtime-Synthesis.html
- GPL-3.0 tool: https://github.com/supercollider/supercollider. Heavy install; strongest music/sound-design capability of the group.

### Faust, ChucK, Pd, pyo
- Faust: output licence depends only on licences of inputs; "Faust libraries and architecture files are compatible with proprietary, non-open source use". https://faustdoc.grame.fr/manual/faq/
- ChucK: MIT/GPL-2+ dual; mentions WebChucK; headless file render not confirmed. https://github.com/ccrma/chuck
- pyo: LGPL-3.0; offline rendering not confirmed. https://github.com/belangeo/pyo
- Pure Data: not researched from a primary source (unverified); patch files are poorly suited to LLM editing anyway.

### Retro SFX parameter tools (sfxr family)
- ZzFX: sounds are a positional array; order from source: volume, randomness, frequency, attack, sustain, release, shape, shapeCurve, slide, deltaSlide, pitchJump, pitchJumpTime, repeatTime, noise, modulation, bitCrush, delay, sustainVolume, decay, tremolo, filter. MIT, "Copyright 2019 Frank Force". Sources: https://github.com/KilledByAPixel/ZzFX , https://raw.githubusercontent.com/KilledByAPixel/ZzFX/master/ZzFXMicro.js
- `Math.random` appears once, applied via `randomness` to the start frequency. Offline use means running the same function in Node/headless or saving a wav from the designer ("Offline Playback" refers to the designer's wav export, per the README).
- jsfxr: Apache-2.0, settings = comma-separated array exported from as3sfxr; README documents `jsfxr(array)` returning a URL. https://github.com/mneubrand/jsfxr
- sfxr (DrPetter original): "generator for simple sound effects"; no licence on the page read. https://github.com/grimfang4/sfxr
- Fit: ideal for ticks, hit/miss blips, UI clicks, spell zaps; no music.

### AI generative audio (contrast)
- **Stable Audio Open 1.0**: Stability AI Community License, gated download; up to 47 s stereo 44.1 kHz; research-oriented, "better results for sound effects than music"; determinism unspecified (example seeds a torch generator). Commercial terms are on stability.ai, not on the card. https://huggingface.co/stabilityai/stable-audio-open-1.0
- **AudioCraft (MusicGen/AudioGen)**: code MIT, **model weights CC-BY-NC 4.0** (non-commercial). https://github.com/facebookresearch/audiocraft
- **ElevenLabs SFX API**: `POST /v1/sound-generation`, duration 0.5-30 s, `loop`, `prompt_influence` (higher means less variation), WAV/MP3/Opus outputs (44.1 kHz PCM/WAV needs Pro tier). https://elevenlabs.io/docs/api-reference/text-to-sound-effects/convert . Terms: user retains rights in Output; free tier non-commercial only, paid may be commercial; ElevenLabs gets a perpetual, irrevocable licence to Content. https://elevenlabs.io/terms-of-use . Pricing not stated on the docs page (unverified).
- Verdict: not procedural, not reproducible by text alone (you must commit the generated file), licence/cost friction. Treat as optional for ambience, not for core SFX.

### MCP / agent-oriented tools
Found via a web search (aggregator snippets); only some repos were opened:
- `sfx-gen-mcp` (JimCline): MCP server, local Stable Audio Open, `generate_sfx` -> .wav; server MIT; README: "outputs are usable in commercial projects for organizations under $1M annual revenue"; needs ~10 GB disk, ~12 GB RAM, GPU recommended, HF gated account; 2 commits. https://github.com/JimCline/sfx-gen-mcp (verified by fetch).
- `make-sfx-mcp` (npm): described as MIT, ZzFX-based, returning WAV plus code. **Unverified** (npm page returned 403; claim from search snippet only).
- Also surfaced in search snippets only (**unverified**): ElevenLabs sound-effect MCP, AudioGen MCP, Bfxr2 MCP, a SuperCollider MCP, `mcp-muse` (MIDI/synth), Gemini Audio MCP.
- No MCP is needed: a Python/CLI script the agent can run via Bash is simpler and equally agent-drivable.

### Haskell
- GHC wasm backend has a JS FFI (`foreign import javascript unsafe "..."`, `JSVal` from `GHC.Wasm.Prim`), so Haskell could call `new Audio(url).play()`. https://ghc.gitlab.haskell.org/ghc/doc/users_guide/wasm.html (the page I got was the users-guide wasm chapter via the path `/users_guide/wasm.html`).
- Euterpea 2: Zlib licence, v2.0.8, "Last modified 16-June-2019", claims signal-level synthesis; stale and desktop-oriented. https://github.com/Euterpea/Euterpea2
- csound-expression: "a Haskell framework for computer music"; needs Csound installed (implied); licence not visible. https://github.com/anton-k/csound-expression
- Haskell synth libs are not worth it here: generation is offline, so keep it out of the wasm build entirely.

## Verification without ears

Everything below is plain code, no listening needed (principle; the specific filter docs for ffmpeg `astats`/`volumedetect` were not retrieved, so check flags on first use):
1. Render to wav, then assert in Python: duration, sample rate, peak amplitude (no clipping, i.e. peak <= ~0.95), RMS above silence, no DC offset, no NaN, starts/ends near zero (no click).
2. `sox out.wav -n stat` prints amplitude and frequency stats ("passed unmodified through the SoX processing chain"). Source: https://linux.die.net/man/1/sox
3. Spectrogram/FFT: compute dominant frequency and spectral centroid with numpy, or render a spectrogram PNG (ffmpeg `showspectrumpic`, unverified here) and let the agent read the image.
4. Golden checks: same seed gives byte-identical wav (hash in a test).
Limit: these confirm technical correctness, not taste. A human must still audition the final set once.

## Runtime synthesis (secondary)
- Web Audio API: W3C Working Draft 1.1, 22 September 2026 (https://www.w3.org/TR/webaudio/). Has `OscillatorNode`, `BiquadFilterNode`, `AnalyserNode`, `AudioWorklet`, `OfflineAudioContext`. An `AudioContext` may only start with sticky user activation (spec section on AudioContext), so the first keypress/click must resume it.
- `OfflineAudioContext.startRendering()` returns an `AudioBuffer`; renders faster than real time; Baseline widely available since April 2021 (https://developer.mozilla.org/en-US/docs/Web/API/OfflineAudioContext). It is a browser API, so offline-render in a headless browser, not plain Node (Node point is general knowledge, unverified).
- ZzFX at runtime: <1 KB, MIT; pros: zero asset files; cons: retro SFX only, extra JS interop, `Math.random` caveat.
- Tone.js: MIT, v15.5.73, active (https://github.com/Tonejs/Tone.js); adds ~library weight for something static files can do.

## Format and size conversion
- Generators emit wav; ffmpeg converts (e.g. `ffmpeg -i in.wav -c:a libvorbis -q:a 3 out.ogg`; libvorbis availability in the local build unverified). Short SFX are tiny as 16-bit mono wav; keep wav for SFX (zero decode latency concerns) or ogg/mp3 for music loops. Browser format support not researched from a primary source here (unverified).

## Recommendation

**1. Python (numpy + scipy) generation scripts, committed in-repo, rendering to wav, with ffmpeg for ogg/mp3.** Best fit: fully text-defined, deterministic, agent can run and assert on results, range covers both SFX (ticks, error buzz, spell whoosh via filtered noise) and simple music (a small step-sequencer with chords/arpeggio loops, rendered as a loop). Zero licence issues: output is generated from our own code. Add `python3` with `numpy scipy` and `ffmpeg` to the Nix dev shell (nixpkgs attribute names not verified).

**2. ZzFX parameter arrays (rendered to wav once via Node/the designer) for the retro SFX set** if a quicker, parameter-style palette is wanted; or **Csound** if music quality beyond a hand-rolled sequencer is wanted (LGPL tool; text `.csd`; `csound -W -o out.wav`).
Skip AI models for core assets (licence/cost/determinism), and skip MCP servers (a Bash-run script is enough).

### Proposed layout and integration
- Sources of truth: `tools/audio/*.py` (one function per sound, fixed seeds, a `build.py` that writes all) and a `tools/audio/check.py` doing the asserts above. (`tools/` already exists in the repo.)
- Output: write to `static/src/audio/*.ogg` (and/or `.wav`); **commit the generated files** so the Nix/Obelisk build needs no Python, with the scripts alongside for regeneration. Obelisk serves `static/` assets; the exact asset-path helper (`static` / `$(static ...)` TH macro) was not checked against Obelisk docs here (unverified), so confirm before wiring.
- Playback: add `static/src/js/audio.js` following the `storage.js` convention, e.g. `window.TypeWizardAudio = { play: function(name){...} }`, preloading `new Audio(url)` or decoding into Web Audio buffers, unlocking on first user gesture (autoplay rule above), and swallowing errors like `storage.js` does. Call it from Haskell via GHC wasm JS FFI (`foreign import javascript unsafe "window.TypeWizardAudio.play($1)"`), or through the existing seam the app already uses for storage.
- Latency: for keystroke ticks, prefer Web Audio `AudioBuffer` playback over `HTMLAudioElement` (general guidance; not verified from a primary source here).
