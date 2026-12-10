Type: grilling
Status: resolved
Blocked by: 

# Lessons from the run, and where they go

## Question

Proposed lessons from the implement-spec run (proposed only, none written). For each, decide to write it, where, or drop it.

1. When an implementer moves or adds a HUD line or a menu word, it must check overlap at narrow windows (ticket 22's Streak line landed on the Break menu's `next`; tickets 18, 19, 21 and 25 had similar overlaps). Where: the common brief used for implementers, or `AGENTS.md` "Implementing a spec".
2. Keep one place for the check-time figure so the README and `AGENTS.md` cannot disagree (see "Housekeeping"). Where: README only, with `AGENTS.md` linking to it.
3. `ob-watch` and `ob-run` die in a reboot or sleep; two tickets were then verified against the gates' deployed build and a mutation batch was lost when the scratchpad was wiped. Where: `AGENTS.md` "Builds" (how the orchestrator checks they run before each ticket), and keep screenshots and scripts somewhere durable.
4. Implementers' mutation batches caught weak tests every time (14, 15, 17, 19, 21 to 27), but a mutant killed only by the recorded-Round determinism test is a weak kill (ticket 20: M3, M10, M13, M14). Where: README "Mutation checks".
5. A criterion that cannot happen yet ("a Focus survives the push") should be flagged as untestable in the ticket, not ticked. Where: the issue-tracker doc's "close a ticket" step.
6. The orchestrator closed tickets from reports without reading the code diffs; the final code review was the first full read. Decide whether that is acceptable or a mid-run review is wanted.

Detail: the ticket Review notes and the transcript of the run.

## Answer

All six accepted; written back on 2026-12-10.

1. Overlap check at narrow windows: `common-brief.md` "Overlap", plus a pointer in `AGENTS.md` "Implementing a spec".
2. One figure place: README "Dev loop" only; `AGENTS.md` links to it.
3. Changed by the owner: build with the cabal commands (`tools/check.sh`, `tools/dev.sh`), avoid `ob-*` and nix commands (`ob-run` only for the final wasm smoke check). The orchestrator checks `tools/dev.sh` answers before each ticket; screenshots, scripts and mutation tables live under `.scratch/<effort>/`.
4. Weak kill by the determinism test only: README "Mutation checks" (and one line in `AGENTS.md`).
5. Untestable criterion: `- [~] untestable: <why>`, in `docs/agents/issue-tracker.md`.
6. No mid-run review; the orchestrator skims `git show --stat` and reads the diff when the report names a deviation.
