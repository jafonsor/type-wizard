# Common brief for every ticket

You implement ONE ticket of the fun-mechanics plan. The ticket is your contract.

## Where
- Repo: `/Users/joaorodrigues/devs/type-wizard`, branch `fun-mechanics-build` (already checked out; do not switch, create, merge or push branches).
- Plan: `.scratch/fun-mechanics/spec.md`. It wins over earlier specs, the README and the map tickets.
- Tickets: `.scratch/fun-mechanics-build/issues/NN-*.md`.

## Read first
- Your ticket, and the spec sections it names (plus sections 1, 2, 19, 20).
- `GLOSSARY.md` (use its terms exactly, in code, tests and prose), `docs/adr/`, `AGENTS.md`, `README.md`.
- The decision tickets under `.scratch/fun-mechanics/issues/` and prototypes the spec points to for your area. Prototypes are references for looks only; carry none of their code.
- The code you touch, before changing it.

## How to work
- Test first where practical. Every acceptance criterion must be provable by a named test or a named mechanism. A seed keeps giving a fixed game.
- Stay inside your ticket. What later tickets own is not yours; where you need something a later ticket brings, keep today's behaviour or the stand-in spec section 19 names. Read the neighbouring tickets to find the edge.
- Product decisions (a value, a rule, a player-visible behaviour) that the plan does not cover belong to the owner. Do not invent one silently: keep today's behaviour if you can, and report the question. If you cannot proceed without it, stop and report.
- A decision settled outside the plan files must be written into them (spec or ticket) in the same commit as the code it affects. Anything the ticket asks to be recorded "under Comments" goes under a `## Comments` heading at the bottom of the ticket file.
- Do NOT tick the acceptance criteria or change the ticket's `Status:`. The reviewer does that.
- Update the README so it describes the code as it now is (remove text your change makes false).

## Mutation checks
- Before the gates, write down one mutant per acceptance criterion (the decisive rule, broken on purpose) and run them as one batch with `tools/mutate.sh` (README "Mutation checks"). Run it with `run_in_background` and wait for `DONE`.
- A `SURVIVED` mutant means a weak test: strengthen it and re-run only that mutant. A `BUILD-ERROR` proves nothing: fix the mutant.
- Do not start more batches than that: the reviewer re-runs only the mutants it doubts.

## Overlap
- If you move or add a HUD line or a menu word, check at narrow windows that it overlaps nothing (the Streak line landed on the Break menu's `next` once). Say what widths you checked.

## Gates
- Run `tools/gates.sh <name>` once, when the ticket is done (AGENTS.md "Builds" says how to wait; README "Gates" says what it covers). While iterating use `tools/check.sh` and the running `tools/dev.sh` page, not `ob-*` or nix builds.
- Run `tools/check-words.sh` if you touch the word list or its scripts.
- cabal may rewrite `static/generated/src/Obelisk/Generated/Static.hs`: revert it, never commit it.
- The baseline (case counts) is given in your own brief. Test output uses carriage returns: `tr '\r' '\n'` before grepping `Cases:`.

## Browser verification
- Drive the built page in headless Chrome (`/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`), with a Chrome DevTools Protocol script (node 24 has WebSocket built in). Serve as README "Deploy" describes, or run the built backend.
- Put scripts, exports and screenshots under your session's scratchpad directory, in a `tNN/` folder of its own (NN = ticket number). LOOK at the screenshots you take. Kill any server and Chrome you started.
- Report what you actually observed, and say plainly what you could not verify.

## Commit
- One commit for the ticket. Stage exact paths (never `git add -A` or `.`), and check the staged set (`git status --short`, `git diff --cached --stat`) before committing.
- Subject in the repo's style (see `git log`). End the message with:
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`
- Fix rounds use `git commit --amend`. No push.

## Your final report (it is the only thing returned)
1. Commit hash and subject.
2. The exact gate commands you ran and their results (case counts, warning search), and the mutant table (mutant, KILLED by which test or SURVIVED and what you did).
3. A table: acceptance criterion → the test or mechanism that proves it.
4. Browser verification: what you drove and saw.
5. Every ambiguity, contradiction with the plan, judgement call and anything unfinished.
