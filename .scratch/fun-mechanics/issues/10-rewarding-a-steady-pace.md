Type: prototype
Status: resolved
Blocked by: 01, 04

# Rewarding a steady pace

## Question

How should the game get the player to hold a words-per-minute pace, to train consistency?

- How pace is measured during play (window, errors, pauses with nothing to type). Today's words per minute is a Round average of correct letters, with no spaces.
- Who sets the target: the player, the game from past Rounds, or the Round's stage.
- How it fits the spawn ceiling: a player cannot hold a pace higher than Enemies arrive.
- What holding it gives and what missing it costs.
- How it is shown without pulling the eyes off the Words. Settle this by playing a prototype.

## Answer

Agreed with the owner, 2026-11-29, after playing two [prototypes](../prototypes/10-steady-pace/bar.html).

### What it rewards

- The reward is for typing constantly and fast, not for holding a set speed. No target speed is measured or shown. Letting Enemies gather and then typing them in one go is the intended way to charge high.
- This answers the spawn ceiling: the highest Charge Levels need typing faster than Enemies arrive, so they have to be stocked up.

### The bar

| Part | Behaviour |
|---|---|
| Filling | Every correct letter typed on an Enemy adds one, Mini-boss and Boss Words included. Shop typing adds nothing |
| Draining | All the time: between Words, in breathers and on an empty field. Faster in each higher quarter of the bar, as the fill stands |
| Drain speed | A share of the Comfortable Pace in letters per second: about 0.4, 0.65, 0.9 and 1.15 from the lowest quarter up (at 40 wpm, about 16, 26, 36 and 46 wpm) |
| Frozen | During a Break and a Bomb's activation challenge |
| Typo | Costs nothing beyond the wrong letter not filling it (Lock already costs time, and the Typo clears the Streak) |
| Round | One bar, empty at the start, kept to the end, continued play included |

### Levels and the Sticky Fill

- 4 Charge Levels of 12 letters each.
- A second, paler Sticky Fill rises with the bar. Once the bar is below it, it stays still for 1 second, then slides down smoothly, faster than the drain, until the two meet. It stays still again after the bar next rises above it.
- The Charge Level is the one the Sticky Fill reaches. Powers read it at the Kill, the last letter included, so what is shown is what a Power does.

### How it looks

- A wide segmented bar at the bottom edge, one segment per Charge Level, coloured by the current one, with a short pulse on gaining a Level. Enemies and their Words are drawn over it.
- While a freeze or push back Power Enemy is alive, circles around the Player in the Power's colour show every Charge Level's reach faintly, with the current one bright and its area tinted. They cross-fade between Levels, quickly in and slowly out. Nothing on the circles shows progress to the next Level.

### Rejected

- Measuring rhythm: staying near your own recent speed, a wpm floor from the Comfortable Pace or the Round's pace, and evenly spaced keys. It was hard to tell how fast to type, and it held back typing fast through gathered Enemies.
- A needle dial, a pacer under the Word, a ring around the Player, a speed tape, and a bar under or following the Focused Word.
- A Typo cost on the bar.
- Corner marks, lit background dots and a single thin circle for the reach; a disc or an arc showing progress to the next Level (it blurred what the actual reach was).
- Locking only the display (it has to match the mechanics), a Level kept by a timer alone, and a Sticky Fill that drops or trails in jumps.

### Rules this changes

- How much and how fast the player types correct letters sets how strong a freeze, push back or double Points Power is. This replaces the steady rhythm in "Power Enemies".
- A Charge Level can outlast the fill that earned it, for a moment.

All numbers are starting values for the balancing still to come, the reach and duration of each Level included. Because the drain follows the Comfortable Pace, lowering that setting makes charging easier as well as the Round.

Glossary updated: Charge; new: Charge Level, Sticky Fill.

## Comments

- 2026-11-28, from the owner during "Shape of a Round": a rhythm held for a while earns a reward, and the faster the held rate, the greater the reward. The goal is that slower players can still take part in the mechanic while improvement is rewarded.
- 2026-11-28, from "Shape of a Round": a Comfortable Pace setting drives how fast Enemies spawn, so over a long stretch a player cannot type faster than the setting lets Enemies appear. A higher setting leaves room to hold a higher rate.
- 2026-11-28, from "Power Enemies": the reward for a steady pace is the Charge: one per Round, building while the rhythm is stable, always shown, not used up when read. It sets the radius of the freeze and push back Powers and how long more Points lasts; with no Charge a Power is still small but given. The owner suggested a needle that helps hold the rhythm. To settle here: how rhythm is measured, the speed aimed at (and whether holding a faster one earns more, as noted above), how fast the Charge builds and falls, what a Typo does to it, how Breaks, breathers, an empty field, Mini-boss Words and the Bomb challenge affect it, and how it and the faint range circle look.
- 2026-11-29. Prototype built, waiting for the owner to play it: [steady pace prototype](../prototypes/10-steady-pace/index.html) (throwaway, uncommitted; edit `template.html` and run `build.py` to change it). Looks: A needle by the Player, B pacer under the Focused Word, C ring around the Player, D tape at the bottom edge. Measures, all judging the same typing side by side: near your own recent speed, a floor at a share of the Comfortable Pace, a floor at a share of the Round's current pace, evenly spaced keys. All measure only inside a Word, so waiting between Words, breathers and Breaks never count. All numbers are placeholders, not decisions. Left out: the Bomb challenge, the Shop, the Camera.
- 2026-11-29, from the owner after playing the first prototype: the rhythm mechanic is hard to understand (it was unclear how fast to type). The reward should be for constant typing, and charging high should come from letting Enemies gather and then typing fast and consistently; holding a fixed speed is not wanted. B (pacer under the Word) was liked most, but shows nothing between Words, and typing between Words should be measured too.
- 2026-11-29, decided by the owner: the Charge is a bar that fills on each correct letter and drains constantly. The bar is split into ranges, and each range is a level of intensity for the Powers. This replaces every rhythm measure in the first prototype. At resolution the glossary's Charge entry and the Charge part of "Power Enemies" need to change to match.
- 2026-11-29. Second prototype built, waiting for the owner to play it: [charge bar prototype](../prototypes/10-steady-pace/bar.html) (`template-bar.html`, same `build.py`). Places: A one bar that travels between the Focused Word and the Player, B one that waits where the last Word was, C one under the Player plus a copy under the Word, D a ring around the Player, E (added at the owner's request) a wide bar at the bottom edge. Drain, judging the same typing side by side: faster in each higher range, faster the fuller it is, one speed. Defaults, none decided: 4 ranges of 12 letters, drain scaled by the Comfortable Pace, a Typo costs half a range, a Break holds the bar.
- 2026-11-29, from the owner: the dashed line (Enemies alive) on the end graph was confusing; removed.
- 2026-11-29, from the owner after playing the second prototype: "way better". Agreed: E, a bar at the bottom edge; drain faster at each higher level, scaled by the Comfortable Pace; a Typo costs the bar nothing beyond the letter not filling it; 4 levels of 12 letters, draining during breathers and holding in a Break; the bar holds during a Bomb's activation challenge; a segment is called a Charge Level.
- 2026-11-29, from the owner on the reach circle: show every level's reach faintly with the current one highlighted, plus a faint circle that grows as the player gets closer to the next level, so the circles explain themselves and indicate the bar's fill. Added to `bar.html`, whose defaults now match the choices above; waiting for the owner to see it. The prototype's reaches were shortened so the largest circle fits on screen (a placeholder).
- 2026-11-29, from the owner: the circles as first added are too distracting. `bar.html` now offers quieter looks (keys 6 to 9): corner marks (default), lit background dots, one thin circle, and the full circles for comparison.
- 2026-11-29, from the owner on the quieter looks: the full circles are still liked most, but the growing circle does not make the actual reach clear, since the effect is only inside the highlighted circle. `bar.html` now keeps the full circles, tints only the affected area, and shows progress by drawing the next circle as an arc (6, default), not at all (7), or as before (8).
- 2026-11-29, from the owner: 7 (no progress mark on the circles, the bar is enough) is best. Around a boundary the highlight jumps up and down; wanted: a fade out, and the shown level waiting before it drops. Visual only: the owner does not want the level locked in the mechanics. Added to `bar.html`: circles cross-fade (quick in, slow out), and a drop shows after a wait (1 s by default) in the circles and the bar's colour, with an optional thin mark at the true reach while waiting.
- 2026-11-29, from the owner: the faded, waiting display looks right, but visuals must match mechanics, so the Charge Level is sticky in the mechanics too: gained at once, lost only after the bar has stayed below it (1 s in the prototype), and a Power reads that Level. `bar.html` updated.
- 2026-11-29, from the owner: the bottom bar should show the stickiness with two fills, the current progress and a sticky fill whose top is slow to come down. `bar.html` now draws both, and the Level is the one the sticky fill reaches, so the bar shows the rule itself (this replaces the segment outline and the timer that started on slipping below a Level). Two behaviours to compare: the top holds for the wait and then drops (default), or trails as the highest point of the last moments.
- 2026-11-29, from the owner: the sticky fill dropped in steps; wanted smoother. `bar.html` now holds the top still and then slides it down, easing in (speed selectable), until it meets the fill. This replaces both earlier behaviours ("holds, then drops" and "trails behind"). The Level is still the one the sticky top reaches.
- 2026-11-30. Partly replaced by "Balancing numbers": the drain follows the Stage's pace and a Charge Level holds 0.3 x the Stage's wpm in letters.
