## Agent skills

### Issue tracker

Issues and specs live as local markdown under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` plus `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Builds

Iterate with cabal in the dev shell, never `nix build` (not for the loop, not for the gates; the GitHub Action does the nix builds). The loop is `tools/check.sh` and `tools/dev.sh` (below); do not use the `ob-*` commands for it. `ob-run` stays only for the one wasm check at the end (`node tools/smoke.mjs http://localhost:8000`), because `tools/dev.sh` is native. Commands, timings and limits are in the README "Dev loop" (the only place with figures). To see the game, run `.scratch/fun-mechanics-build/issues/07-screenshots/shoot.mjs` against the served page.

`tools/dev.sh` is the fast loop for looking at a change: a hot reload build where an edit reaches the open page in about 1 s with the game state kept (no replaying to stage 3 or the Outpost). Start it once through `direnv exec . tools/dev-up.sh <log-file>` (it waits for "All good" and the page, and stops on an error, a dead process or a timeout), keep a page open on http://localhost:3003/?hook (type `play`), edit, read the log for errors, screenshot the same page. Check a change cheap to expensive: `tools/check.sh`, then `node tools/smoke.mjs` (plays, kills one Enemy, fails on console errors; about 25 s; add `--shot file.png` to screenshot) against `tools/dev.sh`, then the same against the wasm page of `ob-run` (`node tools/smoke.mjs http://localhost:8000`), then `tools/gates.sh` once. It is native and not wasm, so it does not replace `ob-run`, `tools/check.sh` or the gates for finishing a ticket. "Hot reload dev build" in the README has the steps, the restarts it needs and its limits. Stop only what you started.

Also check with `tools/check.sh` (a native `-O1` build of common, renderer and frontend in `dist-newstyle/fast`, which keeps its `.o` files: a few seconds when little changed, about 3.5 minutes the first time; `--test` adds the pure tests, about 15 s, and is what the gates run). It does not cover the wasm-only code. It uses the cached direnv dev shell in `.direnv/`; without the cache every call pays about 45 s for `nix develop`. The cache never refreshes by itself (`.envrc` sets `nix_direnv_manual_reload`, so `cd` does not reload it): when `.direnv/flake-profile-*` is missing, or after you change `flake.nix`, `project.nix`, `shell.nix`, `inputs.nix` or anything under `deps/`, run `.direnv/bin/nix-direnv-reload` once. It evaluates the whole flake, so run it alone, never alongside another nix build or reload. A fresh checkout needs the owner to run `direnv allow` first.

Run the gates with `tools/gates.sh <name>` (see "Gates" in the README), once when a change is done, not after every edit. The gates are tests only, and they run on your own build: `tools/gates.sh` is `tools/check.sh --test` (the pure tests of common, renderer and frontend, the page's local build included, and no warnings), built at `-O1` in `dist-newstyle/fast`, whose `.o` files your earlier `check.sh` runs left there, so only what changed is compiled (first run about 3.5 minutes, then 25 to 35 s). Do not clean `dist-newstyle/fast`. They build no wasm and use no nix: the wasm-only code is checked by `ob-run`'s log and `node tools/smoke.mjs http://localhost:8000`, and the clean builds (`.#haskell-nix`, `.#local`, the check that the deployed build has no Settings page, the nix test checks) and the deploy are the GitHub Action's on each push to `main` (`.github/workflows/deploy.yml`): do not run them yourself unless a change can only show there. Do not force a rebuild (`--rebuild`) to see warnings: `nix log <derivation>` already has them. The script writes `$GATES_OUT/<name>/DONE` (default `$TMPDIR/type-wizard-gates`) as its last step, holding a fingerprint of the tree; a reviewer whose tree has the same fingerprint need not run the gates again.

Waiting without hanging the session:

- Start a long build or `tools/gates.sh` with `run_in_background`; you are notified when it exits, so do not poll for it. Otherwise run it in the foreground, or `wait` on its PID.
- A wait must be able to fail: use `tools/wait-for.sh <timeout-s> <pid|-> <file> <ok-regex> <fail-regex>` (exits 0 ok, 1 fail pattern, 2 process ended, 3 timeout), never a bare `until [ -f ... ]` or `until grep -q ...` that only knows success. When the thing you wait for is a command you started with `run_in_background`, do not wait at all: its exit notifies you, and its exit code is the answer.
- Never wait with `pgrep -f <name>` (`nix build`, `gates.sh`, ...). The waiting shell's own command line contains the name, so it matches itself and never ends. If a name match is unavoidable, use `pgrep -f "[g]ates.sh"`.
- Cap every `until`/`while` loop, with `timeout 600 ...` or a `for i in $(seq 1 N)` bound.
- Wait on a sentinel file the process writes (such as `DONE`), not on text inside a log.
- Only wait on files this session created, never another session's `tasks/` output.
- When a ticket is finished, stop any background tasks it started (`TaskStop`).

## Implementing a spec

Before the first ticket, start `tools/dev.sh` (see "Builds"); before each later ticket, check it still answers on http://localhost:3003/ and restart it if a reboot or sleep killed it. Keep screenshots and scripts under `.scratch/<effort>/`, never in the scratchpad (it gets wiped). Implement the tickets one at a time. Run one implementer subagent, in the foreground, and merge its work into the integration branch before the next starts. Do not run implementers in parallel or in the background, even when several tickets are on the frontier: concurrent nix builds compete for the same cores and store, and the tickets edit overlapping files. This overrides the concurrency in `/implement-spec`.

Keep the git flow simple. The implementer works directly on the integration branch in the main checkout and commits there: no worktrees, no per-ticket branches, no merger subagent, no merging between branches. This overrides the worktree, branch and merge steps of `/implement-spec`. (A fresh worktree cannot build anyway: `deps/obelisk` is an empty submodule and the gitignored `flake.lock` is missing.)

Each implementer works test-first (the `tdd` skill): for each acceptance criterion it writes the test, runs it and sees it fail for the right reason, then writes the code and sees it pass, and lists the criteria with their red-then-green evidence in its report. This overrides the review step of `/implement-spec` that breaks the rules again.

Before closing a ticket the orchestrator skims `git show --stat` and reads the diff when the report names a deviation. An implementer that moves or adds a HUD line or a menu word checks overlap at narrow windows (`common-brief.md`, "Overlap"). When you write a common brief, give the implementer one screenshot per screen, at 600x400 only (`--size 600x400`), never the same screen at several window sizes: every image read stays in the context, and the geometry tests cover the other widths.

Each implementer runs `tools/gates.sh` once, when its ticket is done. After the last ticket, run it once on the integration branch, before and after the code-review fixes.

The last step of a spec, after the code-review fixes and the final `tools/gates.sh`, is the one `nix build` of the deployed binary (README "Builds"): `nix build .#haskell-nix --cores 4 -L > $TMPDIR/nix-build.log 2>&1`, with the output to a file so the compile logs never enter the context. Run it with `run_in_background` and `git add -N` any new file first. Read the log (its tail) only if the exit code is not 0. This is the one exception to "never `nix build`" in "Builds"; the loop and the gates stay on cabal.
