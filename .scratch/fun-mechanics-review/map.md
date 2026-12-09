Labels: wayfinder:map

# Map: Fun mechanics, review of the build

## Destination

Every question the build of the fun-mechanics plan left for the owner is decided, and the decisions are written back where they belong (the spec, a follow-up ticket or a lesson), so the next round of work starts from a clear spec. The code is built and merged: this map decides, it ships no game code.

## Notes

- Source: the `/implement-spec` run of `.scratch/fun-mechanics/spec.md` (tickets 01 to 27 in `.scratch/fun-mechanics-build/issues/`, each closed with a `### Review` note that holds the detail), merged as `5695b54` into `fun-mechanics` on 2026-12-07. Nothing is pushed: the push is the owner's.
- The code review since `8b67172` found no spec number broken. Its accepted fixes are in `ba455a7`; its declined findings are recorded in the ticket 27 file under "Code review since 8b67172".
- Use the glossary's terms exactly (`GLOSSARY.md`). A decision that changes a rule goes into `.scratch/fun-mechanics/spec.md` (the spec wins) and, if code must change, into a new implementation ticket under `.scratch/fun-mechanics-build/issues/`.
- The owner said the card layouts are judged at the end, with every upgrade in place: that moment is now (first ticket).
- Skills: grilling tickets call `grilling` and `domain-modeling`.
- Planning only: no game code here.

## Decisions so far

<!-- one line per resolved ticket: gist + link -->

## Not yet specified

- Balance after play: how hard the 18 Stages feel with every Upgrade, Power, Bomb and Comet in play. The owner has not played a full Round with everything yet; tickets will follow from that session ("Play a full Round and check what was never seen").

## Out of scope

- New mechanics beyond `.scratch/fun-mechanics/spec.md`.
