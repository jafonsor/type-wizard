Type: task (AFK)
Status: resolved
Blocked by: none

# Assemble the amendment

## Question

Write `.scratch/streak-charge-and-menus/spec.md`, the destination: a decision-complete amendment to `.scratch/fun-mechanics/spec.md`. Read tickets 01 to 09 (their `## Answer` sections) and the prototypes, then write:

1. Every rule it changes, by section of the fun-mechanics spec (Charge in 11, menus and screens in 12 to 14, Hangar in 7), using `GLOSSARY.md` terms exactly (Charge Step, Rhythm, Bonus, Longest Streak).
2. The changes to the settings (20 Charge Steps of 8 letters, speed ladder 20 to 200 wpm, Enemy speed × 0.6, pace × 1.25, Hangar prices 20/30/40/50 Bolts, Outpost cards 15/25/40).
3. The GLOSSARY.md edits (the working tree already has one uncommitted change: check it first).
4. The slicing into implementation tickets, each with acceptance criteria, blocked-by lines and one mutant per criterion where it is a rule.

Nothing is open for the owner: the Outpost card words are decided (`heals`, `chills`, `pushes`, `doubles`, ticket 09), so this ticket is AFK.

Narrow windows are out of scope: the owner ruled them out of this effort. Add no 320 px or narrow-width criterion; the existing ring behaviour and the AGENTS.md overlap rule for implementers stand as they are.

Resolved when the spec is written and the map's Not yet specified is empty.

## Answer

Written: [spec.md](../spec.md). Sections: A1 to A11 (every rule that changes, by fun-mechanics section), B (settings), C (glossary edits), D (layout work), E (12 implementation tickets with criteria and blocked-by), F (checks). Nothing needed the owner. Points to check when slicing: the per-Step reach increments are the exact end-to-end values (0.447 and 0.237) where ticket 03 said +0.45 and +0.24; the Bonus table (+1 to +5 in groups) and Rhythm timings come from the ticket 01/02 prototype and are playtest settings; ticket 05 overrides the map note that hid the Charge bar.
