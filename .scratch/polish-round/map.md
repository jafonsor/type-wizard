Labels: wayfinder:map

# Map: Polish round

## Destination

A decision-complete spec amendment at `.scratch/polish-round/spec.md`, in the style of `.scratch/streak-charge-and-menus/spec.md`: every rule it changes, the settings and glossary edits, sliced into implementation tickets. Planning only: no game code ships from this map.

## Notes

- Domain: the typing game in `GLOSSARY.md`; current rules are the specs under `.scratch/fun-mechanics/` and `.scratch/streak-charge-and-menus/`, `docs/adr/` and the README. Use the glossary's terms exactly. Skills: grilling tickets call `grilling` and `domain-modeling`; prototype tickets call `prototype`.
- Owner's list, 2026-12-11: ten small improvements to the Outpost, Hangar, Bomb Challenge, Charge bar and multi-word Enemies, plus a new spacebar key.
- Decided while charting (owner said yes to each):
  - One effort, one destination (the spec amendment).
  - Outpost: every Power kind and Comet kind not yet unlocked in the Hangar shows in the dim locked look ("Unlock in Hangar"), after the buyable ones; typing a locked word plays the unaffordable shake.
  - Outpost and Hangar: the squares around the icons are removed; the icon, bracketed word, text and price stay, nothing drawn around the icon.
  - Charge bar: the charging Charge Step glows more, and the glow must stay on that step and not spill into the next one (the screenshot shows a frame overflowing into the neighbour).
  - Charge bar: becomes transparent when Enemies are behind it.
  - Mini-boss and Boss lists: the Words that are not the active (top) Word are drawn below everything else (Enemy bodies and other Words).
  - Mini-boss and Boss lists: the Words below the top one are not shown until the top Word shows, which matters when the Enemy enters from the top of the screen.
  - Spacebar: a hold key (not a toggle) that freezes the Charge's drain and makes the Enemies, and the stars, move faster towards the centre. The prototype compares variants on this base.
  - The Points and Bolts counter placement is chosen from about 4 creative prototype options.
  - The Bomb range reuses the Charge's range logic (Charge Step ladder, Sticky Fill lag) so nothing on screen jumps.
- Prototypes are rough and throwaway, kept in `.scratch/polish-round/prototypes/`.

## Decisions so far

<!-- one line per resolved ticket: gist + link -->

- [Spacebar speed-up](issues/01-spacebar-speed-up.md): hold space = Enemies and stars 2x, short green streaks, Charge frozen and drawn gray in a rectangle, no typing while held.
- [Points and Bolts counter](issues/02-points-and-bolts-counter.md): a huge faint number behind the ship (Outpost Points, Hangar Bolts), with a small currency word; replaces the small lines.
- [Live Bomb range and Typo animation](issues/03-live-bomb-range.md): running-average wpm, circle plus a 20-Step bar, range snaps to Steps but draws eased, Typo shakes the Word 0.6 s before the lowest-range blast.
- [Spacebar edge cases](issues/05-spacebar-edge-cases.md): space is inert in a Bomb Challenge, Break and Outpost; a Focus is kept; the Rhythm Bonus clock stops while held; 2x is a setting (`spaceSpeedFactor`); no in-game hint.
- [Assemble the amendment](issues/04-assemble-the-amendment.md): [spec.md](spec.md) written, 8 build tickets in `../polish-round-build/issues/`.

## Not yet specified

(none)


## Out of scope

- New Powers, new Comet kinds, new Stages or Enemy shapes.
