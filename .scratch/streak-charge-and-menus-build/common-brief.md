# Common brief for implementers (streak-charge-and-menus-build)

Read first: `.scratch/streak-charge-and-menus/spec.md` (the amendment; section A is the rules, E the tickets, F the checks), your ticket in `issues/`, `AGENTS.md`, and `.scratch/fun-mechanics-build/handover/common-brief.md` (tdd, mutants, overlap, gates, browser verification: all of it applies here). The amended fun-mechanics spec is `.scratch/fun-mechanics/spec.md`; where they disagree the amendment wins.

- Work directly on branch `streak-charge-and-menus-build` in the main checkout, no worktree, no new branch. Commit on it when the ticket is done.
- Use the `tdd` skill. Take only your ticket; where a later ticket brings the rest, keep today's behaviour (spec section E).
- Checks: `tools/check.sh` while iterating, a batch of mutants with `tools/mutate.sh` (about one per acceptance criterion, a results table in your report), `tools/gates.sh <name>` once at the end. A mutant killed only by the recorded-Round determinism test is a weak kill.
- Browser checks on the `tools/dev.sh` page (the orchestrator keeps it running on http://localhost:3003/), by staged URL.
- Close the ticket as `docs/agents/issue-tracker.md` says: tick criteria (`- [~] untestable: why` if one cannot happen yet), `**Status:** done`, closing commit under `## Comments`. Screenshots and mutant tables go in `.scratch/streak-charge-and-menus-build/<NN>-*/`.
- Report: what changed, deviations from the spec (name each), the mutant table, gate result, widths checked for overlap. Keep it short.
