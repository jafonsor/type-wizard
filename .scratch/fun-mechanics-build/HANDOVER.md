# Handover: implementing the fun-mechanics plan (tickets 07 to 27)

Written 2026-12-01. The previous session ran `/implement-spec .scratch/fun-mechanics-build/issues/` (the trailing comma in the original command was a typo) and was paused by the user after ticket 06.

## Where things stand

- Plan: `.scratch/fun-mechanics/spec.md` (wins over the README and earlier specs). Tickets: `.scratch/fun-mechanics-build/issues/NN-*.md`, 27 of them.
- Branch: `fun-mechanics-build`, cut from the fork `fun-mechanics` (8b67172). The run ends by merging back into `fun-mechanics`.
- Done and closed, one commit each:

  | Ticket | Commit | Subject |
  |---|---|---|
  | 01 | 30d52c8 | Tiers become Stages |
  | 02 | 0871061 | Split the game state and the scene builder by concern |
  | 03 | a71900a | Grow the word list to Words of up to 14 letters |
  | 04 | 1077fb4 | Keep Settings in a local build only |
  | 05 | 5e7adf8 | Apply settings to the Round in play, with a settings panel in the local build |
  | 06 | 29e18b5 | Give the saved progress its new shape and remove Total Points |

- Baseline at HEAD 29e18b5: common-test 662 cases, renderer-test 36 cases, check-words 38352, forced rebuilds warning-free.
- Not mine, not to be committed or reverted unless the owner says so: ` M AGENTS.md` (adds the "Builds" section: `tools/gates.sh <name>`, wait on sentinel files, cap loops, `TaskStop` background tasks when a ticket finishes) and untracked `tools/gates.sh`. Also modified: `README.md` (the "Gates" section). Check `git status` first.

## The method (the `implement-spec` skill, rules that matter)

1. One ticket in flight. Dispatch ONE subagent per ticket with a full brief (the ticket is the contract). Start from `handover/common-brief.md` in this folder (the common brief, with the gates and commit discipline).
2. Review the diff, not the summary. For each acceptance criterion find the mechanism that proves it and read it.
3. Run the gates yourself (see below). Read the implementer's mutant table (see "Mutation checks" below) and re-run the two or three mutants you doubt with `tools/mutate.sh`; do not redo the batch.
4. Fix rounds go to the SAME subagent via SendMessage, with `git commit --amend`. History stays one commit per ticket.
5. Close the ticket: tick the criteria, set `**Status:** done` (the done state named in `docs/agents/triage-labels.md`), append a `### Review, <date>` note, and `git add <ticket> && git commit --amend --no-edit` (stage exact paths only).
6. Product decisions the plan does not cover (a value, a rule, anything the player sees) belong to the owner: ask. Anything that contradicts a plan recommendation is stop-and-ask.
7. Commit messages end with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. No push (pushing, enabling Pages and workflow runs are the owner's).
8. Keep the user's name, project, email and other personal details out of any request to outside services.

## Gates (run all of them, yourself, once per ticket when it is done)

- Repo: `tools/gates.sh <name>` (README "Gates"; it writes `$GATES_OUT/<name>/DONE` last, default `$TMPDIR/type-wizard-gates`). Wait for it in the foreground or with `run_in_background`; never `pgrep -f "nix build"`; cap every loop.
- The previous session used its own equivalent, `handover/gates.sh` here (copy it to a scratch folder and run `bash gates.sh <name>`). It builds the deployed `.#haskell-nix` (= `.#default`) and the local `.#local` builds and both checks (`.#checks.aarch64-darwin.common-test`, `.renderer-test`) into `gates/<name>/` (`result` = deployed, `result-1` = local), forces a rebuild for warnings, and prints `git status --short`.
- Forced warning check: `nix build '<drv>^*' --rebuild --cores 4 -L`. "may not be deterministic" is harmless. Warning regex: `\.hs:[0-9]+:[0-9]+.*warning`.
- Nix sees only git-tracked files: `git add -N` new files. Use `--cores 4`, one nix build at a time.
- Test output uses carriage returns: `tr '\r' '\n'` before grepping `Cases:`.
- Cabal may rewrite `static/generated/src/Obelisk/Generated/Static.hs`: revert it, never commit it.
- Also run the repo harnesses (`tools/check-builds.sh`, the word-list check) and do the manual browser verification (below).

## Browser verification (driven by you)

- Headless Chrome at `/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`, driven by node 24 CDP scripts.
- Export both builds under one origin: `tools/export-site.sh <result> <dir>/<name> /<name>/`, then serve with `python3 -I -m http.server <port> --bind 127.0.0.1 --directory <pages>`.
- A Round can take up to ~3 minutes to end, so scripted scenarios are slow; do not mistake slow for hung. Kill servers and Chrome afterwards.

## Mutation checks

`tools/mutate.sh` (README "Mutation checks"). Never `git checkout HEAD -- common` to undo a mutant: the tree may hold uncommitted work.

## Dependencies and order

01 none; 02:01; 03 none; 04:01; 05:02,04; 06 none; 07:02,04; 08:07; 09:08; 10:02,03,04; 11:06,10; 12:07,10; 13:09,10; 14:13; 15:12,13; 16:11,14,15; 17:16; 18:16; 19:18; 20:17,19; 21:20; 22:15; 23:20,22; 24:23; 25:24; 26:14,21,25; 27:26.

Planned order from here: **07 → 10 → 11 → 12 → 08 (ask the owner) → 09 → 13 … 27.**

- Ticket 08 is `ready-for-human`: the owner checks pixel text and zoom. Ticket 07 records screenshots under its Comments for that. Stop and ask the owner before 08.
- Next action: dispatch ticket 07 (`issues/07-pixel-text-and-view.md`), baseline HEAD 29e18b5.

## Notes for the next briefs

- Ticket 10: the most carried Words of one length with two per start letter is 46 (11 and 12 letters), 44 (13), 41 (14), 51 (9), 52 (10).
- Ticket 04 left no table support in the settings (one `Field` per value). The "no two fields share a description" test needs adapting for per-column descriptions.
- Ticket 13: `onKill` is whole in `State/Score.hs`; removing an Enemy will need separating from payment.
- Ticket 12: the brief must pin that the Hit flash drawn under the HUD fails no test (a gap that was there before).
- Ticket 21: cutting ranks above lowered maxima is its job (ranks and Stage ceilings are stand-ins, 99 and 18, from ticket 06).

## Architecture the tickets build on

- Packages: `common` (pure logic, HUnit tests in `common/test`), `renderer`, `frontend` (reflex-dom, Obelisk v2, wasm), `backend`. Nix flake.
- Defaults live in `common/defaults.json`, embedded by Template Haskell (`embedDefaults`, validated at compile time). Settings are stored only as differences under `typewizard.local.settings`. Saves are under `typewizard.save` (deployed) and `typewizard.local.save` (local). The old `typewizard.settings` key is never read.
- `Game.Settings` (interface, field table, clamp, stored form, defaults file) with `Game/Settings/{Fields,Record,DefaultsFile}.hs`. The Settings page of the local build runs from the same field table.
- `Game.State` (inputs, `step`) with `State/{Core,Hits,Round,Score,Spawn,Typing}.hs`. Live settings: `GameState.liveSettings` is taken from each `step` call. Records keep the values made at creation. `SettingsPanel Bool` is an input. The ticket 05 Comments hold the table of when each setting takes hold.
- `Game.Scene` with `Scene/{World,Hud,Paint}.hs`.
- Save v2 (`Game.Save`: `decodeSave :: Text -> LoadedSave`, `SaveSlot` locks the slot when a record is from a newer version).
- `Game.Build`: `Build = Deployed | Local`.

## Open items for the owner (put them in the final report)

1. First Enemy appears about 0.54 s later on a fresh page load with the 14-letter list (median 844 → 1,381 ms). `.scratch/first-enemy-delay/issues/01` is still needed.
2. Offensive-looking words remain in the word list.
3. A Tick is sometimes applied only at the next wasm call when requestAnimationFrame is stepped by hand (old and new builds).
4. Ticket 04: the upper ends of the widened ranges are the agent's choices and need the owner's review (list in ticket 04 Comments). After retuning defaults with "Copy defaults file", two spec-pin tests fail until updated. 1000 Lives draws one row of squares under the Points lines.
5. Ticket 04: the forced rebuild of wasm `common` stalled once (not reproduced). Watch in CI, which has not run. Push, Pages and the workflow are the owner's.
6. Ticket 05 questions: Escape while the panel is open (does nothing now); Menu while the panel is open (leaves the Round); whether clicking the field closes the panel; "never goes back" with the 18-Stage table; the Camera slide clamp when the view shrinks.
7. Ticket 06: a newer-version save shows no words, only `data-save-locked`; Reset progress overwrites a newer record (the agent's call); `roundEnded` is kept but unused in the app. Minor test gap: the Bolts clamp on encoding has no test of its own.

## After the last ticket

1. Run `/code-review` since 8b67172 (both axes). Apply the accepted findings in one cleanup commit; record each declined finding with its reason in the ticket files.
2. Record the manual-verification outcome in the ticket files.
3. `git merge-base --is-ancestor fun-mechanics fun-mechanics-build`; then `git checkout fun-mechanics && git merge --no-ff fun-mechanics-build`. Leave the push to the owner.
4. Final report: per ticket (complete?, commit, contradictions with the plan), the merge, open product questions, and proposed lessons with where to write them (propose, do not write).

## Files in this folder

- `HANDOVER.md`: this file.
- `handover/common-brief.md`: the common brief the previous session prepended to each ticket brief.
- `handover/gates.sh`: the previous session's gates script (the repo's `tools/gates.sh` is the newer equivalent).

These are untracked; commit them or delete them as you like. The previous session's transcript is at `/Users/joaorodrigues/.claude/projects/-Users-joaorodrigues-devs-type-wizard/fa73be15-fb8a-4cc0-b39a-7dd15455c711.jsonl`.

## To resume

Start a new session in `/Users/joaorodrigues/devs/type-wizard` on branch `fun-mechanics-build`, and say: "Read `.scratch/fun-mechanics-build/HANDOVER.md` and continue `/implement-spec .scratch/fun-mechanics-build/issues/` from ticket 07."
