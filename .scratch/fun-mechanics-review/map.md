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

- [Card layouts at the end](issues/01-card-layouts.md): Outpost and Hangar return to the prototype's ring around the ship, with a bullet animation on every pick; no ship/card overlap at any size; Break HUD and card wording kept.
- [Bomb rules the spec left open](issues/02-bombs.md): speed convention, no-Enemy Enter and spent-on-miss kept; range circle gets the Sticky Fill's lag and the reach-circle look; symbols in a Challenge are Typos (follow-up ticket 29).
- [Comet rules the spec left open](issues/03-comets.md): all implementer choices kept (Grace removal, Boss push, per-Enemy Jackpot, reach on all); one switch per Comet kind in the Hangar (follow-up ticket 30); burst 1.5 s and ring 0.9 s fixed.
- [Hangar and Upgrade rules the spec left open](issues/04-hangar-and-upgrades.md): all kept as built (maxima 2/3/3/3 at 25, 60, 150; buying into a switched-off Upgrade keeps it off; "Active Upgrades" Summary block; hint wording); the switch rule is now in spec section 10.
- [Charge and timer rules the spec left open](issues/05-charge-and-timers.md): hold from `Cleared` kept; Sticky Fill reading kept; fixed timer rows kept, Caps Lock line must clear them (follow-up ticket 31); looks accepted as built.
- [Speed and spawn placement](issues/06-pace-and-spawn-points.md): Boss speed cap kept; 3/6/9-gap margins and Bolt-first priority kept; shuffled sets run on across Stages. Spec updated, no code change.
- [Saved progress and the Testing shortcuts](issues/07-saves-and-testing-shortcuts.md): saved Bolts and Reset kept; Starting Stage leaves Furthest Stage clean, newer-save notice and WebGL message (ticket 32); Over-state test restored (ticket 33).
- [Settings panel questions](issues/08-settings-panel.md): Escape closes the panel (ticket 34, with a README note on the spec-pin tests); Menu, field click, Camera clamp and 1000 Lives left as built; widened ranges accepted; "never goes back" holds with the 18-Stage table.
- [Start-up delay, word list and the CI](issues/09-performance-and-words.md): word sets built at app start (ticket 35); offensive-looking words excluded, neutral identity words kept (ticket 36); late Tick ignored; the stalled rebuild waits for the first CI run.
- [Housekeeping and the owner's loose files](issues/10-housekeeping.md): delete the .bak, commit HANDOVER, keep Bench, no refactors; merge `fun-mechanics` into `main` directly without a PR (ticket 37; the push stays the owner's).
- [Lessons from the run, and where they go](issues/11-lessons-for-the-process.md): all six written (overlap check in the brief, one figure place in the README, cabal loop with no `ob-*`/nix and durable files, weak-kill rule, `untestable` criteria, `--stat` skim instead of a mid-run review).

- [Play a full Round and check what was never seen](issues/12-play-and-check.md) (open, claimed): staged URL and `speed=` clock built first (tickets 38 and 39), then an agent walks the checklist.

## Not yet specified

- Balance after play: how hard the 18 Stages feel with every Upgrade, Power, Bomb and Comet in play. The owner has not played a full Round with everything yet; tickets will follow from that session ("Play a full Round and check what was never seen").

## Out of scope

- New mechanics beyond `.scratch/fun-mechanics/spec.md`.
