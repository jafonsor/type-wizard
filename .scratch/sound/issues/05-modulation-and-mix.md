# 05 Modulation and mix

Type: grilling
Status: resolved
Blocked by: 01, 03, 04

## Question

Given the chosen palette, the audio menu and the pipeline: how are the modulated sounds mapped, and how is a busy moment kept listenable?

Decide: how the Bonus maps to the Shot's pitch/brightness; how the Charge Step (1 to 20) maps to the Step-up sound (a rising scale? where does it stop?); the family priorities, the cap on simultaneous voices and what is dropped first; rate limiting for fast typing and for many Kills in one frame (a Shockwave or Bomb); relative loudness between families so typing never drowns the combat; what happens on blur, the Round's pause, a Break and a Speed-up; and the event table (event, family, priority, trigger moment) the spec will carry.

## Answer

Settled with the user (all seven proposals accepted as written).

**Modulation**
- **Shot fired:** Haskell sends `p = Bonus / (Bonus + 30)` (0 at no Bonus, about 0.5 at 30, about 0.77 at 100, never above 1; pure function next to the Bonus, with a test; the 30 is a constant). The picked pew uses `p` as is. A Typo clears the Bonus, so the pew drops to its low pitch at once.
- **Charge Step up:** the picked pentatonic pluck, one note per Step, on a rise only (a fall is silent). Base lowered from 196 to 147 Hz (Step 20 is about 1980 Hz); the triangle overtone is dropped from any note above 1500 Hz. A jump of several Steps plays only the highest Step's note. The Bomb Challenge's live range Steps use the same sound, one note per range Step gained.

**Mix**
- **Tiers.** 3 always plays: Player Hit, Typo, Boss spawn, Stage cleared, Round won and lost, Bomb fired, Bomb explosion. 2 normal: Shot fired, Impacts, Enemy explosion, Charge Step up, Comet and Power effects, Life restored, upgrade bought, cannot-buy error, menu confirmed, Break start, Speed-up engage, Bonus lost. 1 first to go: Points collected, Bolt collected, Bomb fuse ticks. The key click is outside the tiers: never dropped (about two nodes).
- **Voice cap.** 24 live sounds (one per event, not per layer), a constant in `audio.js` to measure later. When full, the oldest sound of the lowest tier is cut with a 10 ms fade; a tier 3 sound is never refused.
- **Rate limits (in JS; Haskell always emits every event).** A minimum gap of 40 ms per code (the key click is exempt and keeps its jitter). In one 100 ms window the 2nd explosion or Impact plays at 70% gain, the 3rd at 50%, later ones are dropped. Points collected: at most one tick per 40 ms, rising a semitone per tick within a burst, reset after 300 ms of quiet.
- **Loudness.** Family gains on the master bus (starting values, tuned by ear): key click 0.5, combat 1.0, pickups 0.6, hazards 1.0, progress and shop 0.9, menus 0.5. One `DynamicsCompressor` before the speakers as a safety limiter. The effects volume step (0 to 10) scales the master gain linearly in tenths.
- **Blur, pause, Break, Speed-up.** While blurred or hidden JS ignores new `play` calls; sounds already started finish. A paused Round (blur, or the web Settings page's panel open) makes no game sounds (`step` emits none) and no key click. The Break and the menus sound as normal. During a Speed-up effects play as normal, typing is ignored so there is no key click, and a short rising whoosh plays once when Space engages, nothing on release.

**Event table** (tier, moment relative to the event; "picked" = the recipe in ticket Sound palette; "new" = built from a variant the user heard in the prototype and retuned by ear at the first playtest)

| Event | Family | Tier | Moment | Recipe |
|---|---|---|---|---|
| Key press | typing | key | the `keydown`, from `keys.js` (letters and Tab) | picked typewriter |
| Shot fired | combat | 2 | Kill, delay 0, param p | picked pew |
| Impact: ordinary | combat | 2 | Kill, + Shot's flight | picked zip-hit |
| Impact: armour hit (Mini-boss/Boss Word that is not the last) | combat | 2 | the Word, + flight | picked ringing ping |
| Impact: Mini-boss/Boss killed | combat | 2 | Kill, + flight | ping, with the explosion |
| Impact: Comet | combat | 2 | Kill, + flight | picked whoosh-pop |
| Impact: Bolt Enemy | combat | 2 | Kill, + flight | picked metal clink |
| Impact: Power Enemy | combat | 2 | Kill, + flight | picked magic trill |
| Enemy explosion | combat | 2 | Kill (not an armour hit), + flight | picked noise sweep |
| Points collected | pickups | 1 | each Plus Sign's arrival at the counter | picked soft tick (rising burst) |
| Bolt collected | pickups | 1 | each nut's arrival | picked two-note |
| Charge Step up | progress | 2 | the Step rises | picked pluck, base 147 Hz |
| Typo (and Lock) | hazards | 3 | the wrong letter; further wrong letters while Locked repeat it at half gain | picked short buzz |
| Bonus lost | hazards | 2 | a Typo clears a Bonus above 0 | new: short falling slide under the Typo buzz |
| Player Hit | hazards | 3 | the Hit | picked alarm drop |
| Life restored | progress | 2 | a Life filled | new: upward arpeggio (upgrade variant A) |
| Comet effect: Shockwave | progress | 2 | at the Comet's Impact | new: explosion plus low sweep |
| Comet effect: Freeze | progress | 2 | at the Comet's Impact | new: glassy ring (Comet variant A) |
| Comet effect: Jackpot | progress | 2 | at the Comet's Impact | new: coin ding (Bolt variant A) |
| Power picked up | progress | 2 | the Power Enemy's Impact, then a second note by kind | trill + new note |
| Upgrade bought | shop | 2 | the purchase's Shot arrives | picked cash ding |
| Cannot buy | shop | 2 | a word typed that cannot be bought | picked double buzz |
| Menu word confirmed | menus | 2 | a menu word completed | new: Points tick one octave up |
| Bomb fired | progress | 3 | the Bomb is fired | new: short rising chirp |
| Bomb fuse tick | progress | 1 | every 0.25 s while burning, faster as it burns | new: tick |
| Bomb explosion | progress | 3 | the Bomb goes off, scaled by range Step | new: big boom (explosion variant B) |
| Boss spawn | progress | 3 | a Boss enters | new: low alarm drop |
| Stage cleared / Break start | progress | 3 / 2 | the Break opens | new: arpeggio |
| Round won | progress | 3 | the final Boss's last Word | new: arpeggio and chord |
| Round lost | progress | 3 | the last Life | new: descending drop |
| Speed-up engage | progress | 2 | Space pressed | new: short rising whoosh |
| Audio-menu samples | menus | 2 | a change in the Settings menu | as decided in Audio menu |
