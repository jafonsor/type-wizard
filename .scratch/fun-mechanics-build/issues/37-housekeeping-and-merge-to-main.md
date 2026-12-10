**Status:** ready-for-agent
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

- [ ] `git status` is clean
- [ ] `main` contains every commit of `fun-mechanics`
- [ ] The README and `AGENTS.md` give the same gates timing
- [ ] Nothing is pushed
