# 04 Sound palette

Type: prototype
Status: resolved
Blocked by: none

## Question

What should the game sound like? Build a throwaway HTML page under `.scratch/sound/prototype/` that synthesises candidates with Web Audio and lets the user press buttons and hear them: the key-press sound (a few variants, with slight random variation so it is not a machine gun), Shot fired at low/mid/high Bonus, an Impact for each Enemy kind (ordinary, Mini-boss/Boss armour hit, Comet, Bolt Enemy, Power Enemy), Enemy explosion, Points and Bolt collected, Charge Step up across the 20 Steps, upgrade bought, cannot-buy error, Typo, Player Hit. The user picks, and the page records the chosen recipes (waveform, envelope, pitch, noise, filter) as parameters a later spec can quote. No game code touched.

## Answer

Prototype: [`prototype/palette.html`](../prototype/palette.html) (throwaway, in-memory). The user picked one variant per sound, no notes. Recipes below are the picked ones: layers of `osc(wave, f0 -> f1, dur, gain)` or `noise(filter, f0 -> f1, q, dur, gain)` (`+at` = start offset in s). Envelope for every layer: 2 ms linear attack to the gain, then exponential decay with time constant `dur / 4`, source stopped at `1.5 * dur`. Pitch jitter = every frequency of a sound times a random factor within +-jitter, and gain within +-15% (only where jitter is above 0). All recipes are the page's `source` strings, so the page is the exact reference; the values here are the ones to quote in the spec.

| Sound | Pick | Layers | Jitter |
|---|---|---|---|
| Key press | C typewriter | noise bandpass 2500 q4 20 ms g.6; osc triangle 1200->600 15 ms g.3 | .08 |
| Shot fired (p = Bonus 0..1) | B pew | osc square (600+900p)->140 90 ms g.22; osc sine (300+400p)->100 90 ms g.3 | .02 |
| Impact, ordinary | C zip-hit | osc square 1000->400 35 ms g.22; noise bandpass 1500->600 q2 40 ms g.4 | .05 |
| Impact, armour hit | B ringing ping | osc sine 1400->1350 180 ms g.4; noise highpass 3500 q.7 30 ms g.5 | .04 |
| Impact, Comet | B whoosh-pop | noise bandpass 3000->800 q1.5 120 ms g.5; osc sine 700->350 50 ms g.3 | .05 |
| Impact, Bolt Enemy | B metal clink | osc triangle 2100->2000 120 ms g.4; noise highpass 5000 20 ms g.3 | .03 |
| Impact, Power Enemy | B magic trill | osc sine 880 70 ms g.3; sine 1175 70 ms g.3 +.05; sine 1480 120 ms g.3 +.1 | .03 |
| Enemy explosion | A noise sweep | noise lowpass 2500->200 q.7 350 ms g.7 | .05 |
| Points collected | B soft tick | osc triangle 900 25 ms g.35 | .10 |
| Bolt collected | B two-note | osc triangle 988 60 ms g.4; triangle 1319 120 ms g.4 +.06 | .02 |
| Charge Step up (i = Step 0..19) | A pentatonic pluck | f = 196 * 2^((pentatonic[i%5] + 12*floor(i/5)) / 12) with pentatonic = 0,2,4,7,9; osc sine f 100 ms g.4; osc triangle 2f 60 ms g.12 | 0 |
| Upgrade bought | B cash ding | osc sine 2093 250 ms g.35; sine 3136 200 ms g.2; noise highpass 6000 30 ms g.3 | 0 |
| Cannot buy | A double buzz | osc square 110 70 ms g.25; square 110 90 ms g.25 +.1 | .02 |
| Typo | A short buzz | osc sawtooth 140->120 80 ms g.3 | .04 |
| Player Hit | B alarm drop | osc sawtooth 400->100 300 ms g.3; noise bandpass 1000->300 q1 150 ms g.3 | .03 |

(Armour hit's noise layer: highpass 3500, q.7, 30 ms, gain .5.)

Facts later tickets need:
- The Charge Step pick reaches 2637 Hz (sine) and 5274 Hz (its triangle octave) at Step 20: check by ear whether the top Steps are too shrill when settling modulation and the master mix; Step 1 is 196 Hz.
- Not picked-for and still open for the mix ticket: the upgrade/Bolt/Power/Comet sounds are all high and bright (sine and triangle, 880 to 3136 Hz), while Typo, Hit and the error are low and rough, so the families separate by register; the explosion is the only long noise sound (350 ms).
- No recipe exists yet for: Life restored, Power picked up, Streak or Bonus lost, Bomb (fired, fuse, explosion), Stage cleared, Break start, Boss spawn, Round won and lost, menu word confirmed, Speed-up, Lock, menu samples. They are new recipes for the mix ticket (or the spec) to define in the same style.
