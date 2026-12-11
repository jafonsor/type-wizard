Labels: wayfinder:map

# Map: Streak, Charge and menus

## Destination

A decision-complete amendment to the fun-mechanics spec at `.scratch/streak-charge-and-menus/spec.md`: the Streak and Charge reworked, Power kinds unlocked one by one in the Hangar, menus whose typable words are plain to see, a Round Summary with one `continue`, and costs shown instead of "not enough" errors. It lists every rule it changes and is ready to slice into implementation tickets. Planning only: no game code ships from this map.

## Notes

- Domain: the typing game in `GLOSSARY.md`; current rules are `.scratch/fun-mechanics/spec.md` (Charge in its section 11, menus and screens in sections 12 to 14, Hangar in section 7), `docs/adr/` and the README. Use the glossary's terms exactly. Skills: grilling tickets call `grilling` and `domain-modeling`; prototype tickets call `prototype`.
- Owner's problems, 2026-12-10: (1) the Charge adds complexity on top of keeping a Streak; (2) Power Enemies are nearly useless and it is hard to tell which Enemy the Player is typing for.
- Decided while charting (owner said yes to each):
  - One effort, one destination (the spec amendment).
  - The blast range of a Power Enemy or Comet is drawn only while the Player types that Enemy's Word, whichever Charge decision wins.
  - The Streak and Charge are merged into one meter, or Enemies are made slower and more numerous, or both: a prototype compares them and a grilling ticket locks the choice.
  - Stages start with only Ordinary and Bolt Enemies. Each of the four Powers (restore Life, freeze, push back, double Points) is a separate Hangar unlock for Bolts, like the Comet kinds. No Power Enemies show, and the Charge bar stays hidden, until the first is bought. Stage 1 must be clearable with no Powers.
  - Typable words share one treatment on every screen (prototype picks the look); clicks stay.
  - The Round Summary and the winning screen offer only `continue`, which leads to the start page; Enter no longer replays.
  - An unaffordable cost is shown with a disabled look (muted, price still readable), the word still typable; a typed unaffordable word plays a shake error animation and shows no message; red stays for Typos and Lock. (No "N more" line: owner dropped it in ticket 08.)
  - More range steps on the Charge: the demand per step does not rise later. Later Stages are harder, so the Player must type faster to reach a bigger area. Early Stages can be passed at low ranges.
- Prototypes are rough and throwaway, kept in `.scratch/streak-charge-and-menus/prototypes/`.

## Decisions so far

<!-- one line per resolved ticket: gist + link -->

- [Merge or crowd](issues/01-merge-or-crowd.md): crowd yes (all Enemies slower and more of them, no special kind); no merged meter, instead the Charge gets many steps with a hidden progress bar per stay, a glow, a flying `+N` to a Bonus counter and a scrolling lens; the lag keeps today's Sticky Fill; only the distance Bonus kept from the extras; stars' colour shows the Power range (to ticket 04).
- [Streak and Charge decision](issues/02-streak-and-charge-decision.md): Charge with many Charge Steps and today's Sticky Fill; new Rhythm (hidden progress, kept going up a step, cleared going down) pays the Bonus by step; a Typo clears Rhythm and Bonus; Bonus and Streak do not carry between Rounds; Streak is just data, Longest Streak kept; Streak Meter removed; Charge Level renamed Charge Step.
- [Range steps and Stage difficulty](issues/03-range-steps-and-stage-difficulty.md): 20 fixed Charge Steps of 8 letters, speed ladder 20 to 200 wpm independent of Stage; same reach ends in more steps; Enemy speed × 0.6 and pace × 1.25 in every Stage; distance Bonus dropped, double Points now applies only inside the reach circle.
- [Range shown while typing](issues/04-range-shown-while-typing.md): one circle for the Focused Enemy only (around the Player, or around a Comet), fades on Typo/Tab/Lock, none for Restore a Life (icon pulse instead); Focus line and dimmed other Words; stars shift hue with the reach, hand over to the circle's hue.
- [Unlocking Power kinds in the Hangar](issues/05-unlocking-power-kinds-in-the-hangar.md): `heal` 20, `chill` 30, `push` 40, `double` 50 Bolts (switches capitalised); Charge bar, Rhythm and Bonus show from the first Round; Power Enemies and any range display wait for an owned Power or Comet kind; effective next Round; 2 per Stage of owned kinds; no gift to existing saves.
- [Look of typable words](issues/06-look-of-typable-words.md): variant B everywhere (bracketed monospace word, typed letters gold, other text dimmed, clicks kept); shops become a circle of Enemies with the word below, Power and Comet looks for those items, pods for the rest; a bought Enemy explodes and returns.
- [Continue and the end-of-Round screens](issues/07-continue-and-the-end-of-round-screens.md): winning screen removed, a win opens the Round Summary directly ("Round won" with the darts ring); the Summary has only `continue` (Escape the same) to the start page, no `hangar`/`again`; Outpost's `next` unchanged; current Streak line dropped.

- [Showing costs the Player can't pay](issues/08-showing-costs-the-player-cant-pay.md): disabled look only (grey Enemy, price readable, no "N more"); typing it plays a shake error, no message; maxed/owned/full/held 2/2 labels for other blocks; Hangar the same in Bolts.
- [Buying Power Enemies during a Stage](issues/09-buying-power-enemies-during-a-stage.md): bought at the Outpost only, with Points, one card per owned kind, 3 per Break at 15/25/40, spawning in the next Stage on top of the 2; words `heals`, `chills`, `pushes`, `doubles`; ticket 08 look.

- [Assemble the amendment](issues/10-assemble-the-amendment.md): [spec.md](spec.md) written: rules A1 to A11, settings, glossary edits, and 12 sliced implementation tickets.

## Not yet specified

- Nothing: the way is clear.

## Out of scope

- Narrow windows (the 320 px Hangar and Outpost rings): the owner ruled them out; the existing ring shrink and the implementers' overlap rule in AGENTS.md stand.
- Any change to Comets' kinds, Bombs, Bosses, Mini-bosses, the Trader Outpost's items and the 18-Stage table beyond what the tickets above need.
