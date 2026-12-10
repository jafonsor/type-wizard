**Status:** done
**Blocked by:** none

# Housekeeping, then merge `fun-mechanics` into `main`

From the review ticket "Housekeeping and the owner's loose files" (`.scratch/fun-mechanics-review/issues/10-housekeeping.md`).

## What to build

- Delete `common/src/Game/Scene/Hull.hs.bak`.
- Commit `.scratch/fun-mechanics-build/HANDOVER.md`, `handover/` and the modified `.scratch/` files.
- README: reconcile the `check.sh --test` timing ("about 2.5 min" with `ob-watch` and `ob-run` running) with the 25 to 35 s in `AGENTS.md`.
- Merge `fun-mechanics` into local `main` (no pull request, no squash).
- Do not push. Tell the owner the merge is done; pushing `main` triggers the deploy.

## Acceptance criteria

- [x] `git status` is clean
- [x] `main` contains every commit of `fun-mechanics`
- [x] The README and `AGENTS.md` give the same gates timing
- [x] Nothing is pushed

## Comments

- Merged `fun-mechanics` into local `main` as a fast-forward (main was an ancestor), tip 4720c57 "Exclude 11 more offensive-looking words by the owner's decision". `Hull.hs.bak` was untracked and ignored; deleted from disk. The HANDOVER files and `.scratch/` were already committed. The README and AGENTS.md already agree on the gates timing (25 to 35 s warm); no "2.5 min" text was left to reconcile. Nothing pushed: `main` is 107 commits ahead of `origin/main`.
