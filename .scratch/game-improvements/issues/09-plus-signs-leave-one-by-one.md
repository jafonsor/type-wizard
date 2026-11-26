# 09: Plus Signs leave one by one

**What to build:** A Kill's Plus Signs leave the Enemy in turn, so they reach the Player visibly apart and the Points Counter can be seen counting up.

**Source:** `.scratch/game-improvements/spec.md` (section 6). Decided by the author on 2026-11-26: "stagger the + sign animation to have more separation": one by one, 0.08 s apart, a big Bonus squeezing the gaps so that all leave within 1.5 s.

**Blocked by:** 08

**Status:** done

- [x] New Animation settings `plusStagger` (gap between two signs), default 0.08 s, range 0 to 0.5, and `plusStaggerMax` (longest time from the first sign leaving to the last), default 1.5 s, range 0 to 5, both on the Settings page
- [x] The i-th of a Kill's n signs (from 0) leaves its hold after `i * gap`, with `gap = plusStagger` when `(n - 1) * plusStagger` is within `plusStaggerMax`, and `plusStaggerMax / (n - 1)` otherwise; a single sign leaves at once
- [x] The random delay and its 0.15 s constant are gone; each sign keeps its random place around the Enemy, and a seed's Words and spawn angles are unchanged
- [x] The delays are fixed at the Kill from the Round's settings, and the Points Counter, record expiry and Round end follow them
- [x] A saved settings record without the new keys loads with the defaults
- [x] Verified in a real browser: with a small and a large Bonus the signs arrive apart and the HUD Points count up over the expected time

## Comments

Criterion to mechanism (tests in `common/test/AnimationTests.hs`, "stagger" group unless said otherwise, and `common/test/Main.hs`):

- Settings: `plusStagger` ("Plus Sign gap (s)", 0.08, 0 to 0.5) and `plusStaggerMax` ("Plus Sign longest stagger (s)", 1.5, 0 to 5), two `real` fields in the Animation group of `Game.Settings.fields`, so the page, codec, clamp and "Reset Animation" come from the table. Tests: "the Plus Sign stagger settings ...", "stored stagger settings are read, and clamped to their ranges", "reset Animation restores the stagger settings", the codec round trip and the count (28 numbers, 14 colours).
- Leaving one by one: `Game.State.signGap cfg n = min plusStagger (plusStaggerMax / max 1 (n - 1))` and `drawSigns` gives sign i (creation order, from 0) the delay `i * gap` in `psDelay`. `min` is the ticket's two cases in one: the quotient is smaller exactly when `(n - 1) * plusStagger` exceeds the cap. Tests: "by default the signs leave in creation order ...", "on screen each sign stays at its place until its turn, then flies", "the gap is the Round's plusStagger", "a single sign leaves at once ...", "within the cap ... never stretched to fill the cap", "at the boundary ...", "past the cap the gaps squeeze evenly ...", "at the defaults 19 signs keep 0.08 s and from 20 they squeeze ...", "a gap of 0 or a cap of 0 ...", "each Kill has its own turns ...".
- Random delay gone: `plusMaxDelay` is deleted from `Game.Layout`, and `drawSigns` draws two numbers per sign (the place) instead of three. Words and spawn angles come from `rng`, which this does not touch. Tests: "the places stay random and do not depend on the gap or the cap", records "... their places use their own generator" (`rng` unchanged by a Kill).
- Fixed at the Kill: the delays are stored in the record, computed from `roundSettings`; `signEnd`, `killAnimEnd`, `Game.Scene.pointsCounter` and `killNodes` are unchanged and read the record. Tests: "the delays are fixed at the Kill from the Round's settings: later settings change nothing" (other settings given to `step` and `buildScene` after the Start), "the Points Counter rises a gap apart ...", "with 41 signs the Points land over the 1.5 s from 11.27", "the record is held until the last sign to leave has landed", "signs still waiting for their turn at Round end leave and finish behind the Summary".
- Saved record without the keys: the field-by-field read keeps the default; the version stays 2. Test: "a saved record without the stagger keys loads with their defaults, keeping the rest" (versions 1 and 2).

Mutation check, each applied alone, `common-test` run, file restored (all red; failing cases in brackets): gap always `cap / (n - 1)` (14); no squeeze (6); `cap / n` (7); strict condition with `cap / n` (6); condition counting `n` gaps instead of `n - 1` (2); delay `(i + 1) * gap` (15); no `max 1` guard, so a single sign with a cap of 0 gets NaN (1); reversed order (12); the settings given at the keystroke instead of the Round's (1); `defaultSettings` instead of the Round's (7); record expiring with its first sign (7); Points Counter ignoring the delay (4); default gap 0.1 (10); default cap 2 (6); gap range to 1 (2); cap range to 10 (2).

At exactly `(n - 1) * plusStagger = plusStaggerMax` both cases of the rule give the same gap, so `<` and `<=` cannot differ there; the boundary tests pin the values and catch a wrong divisor.

Gates: `nix build .#haskell-nix --cores 4` (wasm and native; all ten `common` modules recompiled in both, no warnings in any of our modules' logs); `common-test` Cases: 451 Tried: 451 Errors: 0 Failures: 0; `renderer-test` Cases: 36 Tried: 36 Errors: 0 Failures: 0. The test modules have 11 warnings, two fewer than before (two removed lines used `head`), none new.

A seed's sign places are not those of the build before this ticket (one draw fewer per sign); nothing depends on them.

Browser verification: headless Chrome 1200x800 over CDP against the built backend (port 8793), `?hook`, a version 2 settings record without the new keys unless said, signs and HUD text decoded from the instances of each WebGL draw. Script `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/bd9ced36-4edf-40a8-a1dc-9cad2029d634/scratchpad/t09/check09.mjs`, logs `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/bd9ced36-4edf-40a8-a1dc-9cad2029d634/scratchpad/t09/logs/browser-*.log`, screenshots under `/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/bd9ced36-4edf-40a8-a1dc-9cad2029d634/scratchpad/t09/shots/`. No console errors, renderer errors 0.

- Real clock, 4 signs (Streak 34): first seen moving 0.283, 0.367, 0.433, 0.517 s after the Kill (expected from 0.27, 0.08 apart); "Points 1" to "Points 4" at 1.283, 1.367, 1.433, 1.517 s, with 3, 2, 1, 0 signs drawn (frames every 16.7 ms).
- Real clock, 41 signs (Streak 399): each sign first moved within 0.018 s of `0.27 + i * 0.0375`, the last at 1.783 s; the HUD rose one Point at a time, all 41 steps, from "Points 1" at 1.283 s to "Points 41" at 2.783 s, each within a frame of `1.27 + i * 0.0375`.
- Real clock, stored `plusStagger` 0.5 and cap 5, 4 signs: moving at 0.283, 0.783, 1.283, 1.783 s; Points at 1.283, 1.783, 2.283, 2.783 s.
- Hand-set clock, screenshots viewed: `manual-4/manual-1-t0.390.png` (cluster just leaving), `manual-4/manual-2-t1.020.png` (four signs strung out, clearly apart), `manual-4/manual-3-t1.250.png`, `manual-41/manual-1-t1.020.png` (a stream leaving the cluster), `manual-41/manual-4-t2.025.png` ("Points 21", 20 signs in a line, no cluster left).
- Settings page (`settings/settings-animation.png`): both fields with their labels, 0.08 and 1.5 and their ranges; the record without the keys was written back with the defaults; 9 and 99 clamp to 0.5 and 5; 0.3 and 4 survive a reload; "Reset Animation" restores the defaults.

**Code review (2026-11-26, `fe2a6e3...6533b9d`: the Tab and notes commit, ticket 08 and this ticket).** Spec axis: nothing missing, unasked or wrong. Accepted: the `wordPlateOpacity` field comment no longer reads as a heading for the colour fields; `signGap` is no longer exported. Declined: a `withAlpha` helper in `Game.Scene` (one more of an existing pattern); splitting `drawSigns` into places and delays (one short function, one caller); `Status: done` is not a triage role, but every ticket of this feature uses it.
