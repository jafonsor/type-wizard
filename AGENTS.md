## Agent skills

### Issue tracker

Issues and specs live as local markdown under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` plus `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Builds

While iterating, check with `tools/check.sh` (a native `-O0` build of common, renderer and frontend, 3 to 5 s; `--test` adds the pure tests, about 40 s). It does not cover the wasm-only code. It uses the cached direnv dev shell in `.direnv/`; without the cache every call pays about 45 s for `nix develop`. The cache never refreshes by itself (`.envrc` sets `nix_direnv_manual_reload`, so `cd` does not reload it): when `.direnv/flake-profile-*` is missing, or after you change `flake.nix`, `project.nix`, `shell.nix`, `inputs.nix` or anything under `deps/`, run `.direnv/bin/nix-direnv-reload` once. It evaluates the whole flake, so run it alone, never alongside another nix build or reload. A fresh checkout needs the owner to run `direnv allow` first.

Run the gates with `tools/gates.sh <name>` (see "Gates" in the README), once when a change is done, not after every edit. Do not force a rebuild (`--rebuild`) to see warnings: `nix log <derivation>` already has them. The script writes `$GATES_OUT/<name>/DONE` (default `$TMPDIR/type-wizard-gates`) as its last step, holding a fingerprint of the tree; a reviewer whose tree has the same fingerprint need not run the gates again.

Waiting without hanging the session:

- Start a long build or `tools/gates.sh` with `run_in_background`; you are notified when it exits, so do not poll for it. Otherwise run it in the foreground, or `wait` on its PID.
- Never wait with `pgrep -f <name>` (`nix build`, `gates.sh`, ...). The waiting shell's own command line contains the name, so it matches itself and never ends. If a name match is unavoidable, use `pgrep -f "[g]ates.sh"`.
- Cap every `until`/`while` loop, with `timeout 600 ...` or a `for i in $(seq 1 N)` bound.
- Wait on a sentinel file the process writes (such as `DONE`), not on text inside a log.
- Only wait on files this session created, never another session's `tasks/` output.
- When a ticket is finished, stop any background tasks it started (`TaskStop`).

## Implementing a spec

Implement the tickets one at a time. Run one implementer subagent, in the foreground, and merge its work into the integration branch before the next starts. Do not run implementers in parallel or in the background, even when several tickets are on the frontier: concurrent nix builds compete for the same cores and store, and the tickets edit overlapping files. This overrides the concurrency in `/implement-spec`.

Keep the git flow simple. The implementer works directly on the integration branch in the main checkout and commits there: no worktrees, no per-ticket branches, no merger subagent, no merging between branches. This overrides the worktree, branch and merge steps of `/implement-spec`. (A fresh worktree cannot build anyway: `deps/obelisk` is an empty submodule and the gitignored `flake.lock` is missing.) New files need `git add -N` before a flake build sees them.

Each implementer runs `tools/gates.sh` once, when its ticket is done. After the last ticket, run it once on the integration branch, before and after the code-review fixes.
