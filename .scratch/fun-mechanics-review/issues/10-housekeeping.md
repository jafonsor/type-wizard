Type: grilling
Status: resolved
Blocked by: 

# Housekeeping and the owner's loose files

## Question

1. Your uncommitted/untracked files are still in the checkout: ` M AGENTS.md`, `common/src/Game/Scene/Hull.hs.bak`, `tools/mutate.sh`, plus `.scratch/fun-mechanics-build/HANDOVER.md` and `handover/`. Commit, delete or keep each. `tools/gates.sh` refuses untracked files, so implementers used `git add -N` and `git reset`.
2. `tools/check.sh --test` took 145 to 189 s with ob-watch and ob-run running; README now says about 2.5 min, `AGENTS.md` says about 40 s. Update `AGENTS.md`.
3. Does `frontend/src/Frontend/Bench.hs` still earn its place?
4. Declined code-review refactors: data-clump types for `reach1..4`, `doubleSeconds1..4`, `cometReach1..4` and the Round result's rank fields; shorter README paragraphs (they repeat constants that live in `defaults.json` and `Fields.hs`, so each tuning change edits three places). Do either?
5. Decide whether the merge `5695b54` is pushed and when.

Detail: the ticket 27 file, "Code review since 8b67172".

## Answer

1. Delete `common/src/Game/Scene/Hull.hs.bak`; commit `HANDOVER.md` and `handover/` with the scratch files. `AGENTS.md` and `tools/mutate.sh` are already committed.
2. `AGENTS.md` already says 25 to 35 s for the gates; only the README's "about 2.5 min" for `check.sh --test` under `ob-watch`/`ob-run` needs reconciling.
3. Keep `Frontend.Bench`.
4. Neither refactor: leave the data-clump types and the README paragraphs as built.
5. Merge `fun-mechanics` into `main` directly, no pull request. The owner changed this from "PR now". Pushing `main` runs the GitHub Action's nix builds and the deploy, so the push is the owner's call; follow-up ticket 37 does the local merge and stops before the push.
