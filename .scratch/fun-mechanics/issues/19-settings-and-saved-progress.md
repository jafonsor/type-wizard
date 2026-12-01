Type: grilling
Status: resolved
Blocked by: 18

# Settings and saved progress

## Question

What does the next version keep in settings and saved progress?

- Which new numbers become settings, with their ranges and descriptions (ADR 0005).
- Which settings go, and how changed defaults reach saved settings (ADR 0004).
- What is saved between Rounds (Streak, Bonus, Bolts, Hangar ranks and switches, Comet unlocks) and what happens to progress saved today.

## Answer

Agreed with the owner, 2026-11-30.

### Who the settings are for ([ADR 0007](../../../docs/adr/0007-settings-are-a-playtesting-tool.md))

- The Settings page is a playtesting tool. Compiler pragmas include it only when a build flag is on, in a second local build target. The native build cannot stand in for it, because the renderer never starts there.
- The deployed page uses the defaults in code, ignores stored settings and has no Settings button.
- "Reset progress" moves to the start page, in every build, with its two clicks.

### What is a setting

- Every balance number: the Stage columns, strengths, prices, maximum ranks, counts and timings.
- The 18 Stages are one table. Its columns are pace, length, Word letters, Mini-bosses, Boss Words, Enemy speed and extra letters.
- Fixed: 18 Stages, 4 Charge Levels, 3 shown Words and 3 Waves. The new animation times (Comet burst, Bomb blast, destroyed pieces) are fixed too.
- Starting Lives, Grace Period and Streak group size stay.
- Removed: First Tier, Last Tier, Enemies per Tier, both spawn intervals, Extra spawn distance, and Enemy speed as a single value. There is no single Stage length setting.
- Colours, Camera, Animation and Timing settings stay. Stage colours belong to "Drawing the pixel art". Shot duration defaults to 0.3 s.
- New testing shortcuts: Starting Stage and the saved Bolts. Players still start at Stage 1.
- Descriptions: one per Stage column and one per other setting (ADR 0005). Ranges are wide and only stop values that would break the game. The exact ranges and sentences are written with the spec or the build.

### Defaults

- A diff summary tops the Settings page: each changed value as "name: default → current" with its own reset, or "All defaults".
- All defaults live in one data file in the repo, built into the game. "Copy defaults file" copies the whole file with the current values, to paste over it and commit.
- Starting Stage is not in that file, so the deployed game cannot start late.
- Only values differing from the defaults are stored. The existing migrations go and settings saved today are discarded.

### Changing settings during a Round

- A panel on the game page, opened by a button, pauses the Round. The field stays visible. After closing, a key or click resumes. The same panel is the Settings page reached from the start page. Keys typed into its fields never reach the game.
- A new value applies the next time the game reads it, and nothing already created is rebuilt: Enemy speed, colours and view at once; pace, counts and Word length from the next spawn; Mini-bosses, Bosses, Shots and Plus Signs already out keep theirs; prices and strengths at the next purchase or use; Starting Lives and Starting Stage next Round.
- A shorter time between spawns never releases a burst of overdue Enemies.

### Saved progress

- Kept between Rounds: Streak, Bonus, Bolts, Hangar ranks and switches, Comet unlocks, the Furthest Stage and whether a Round was ever won.
- Total Points is discarded and Bolts start at 0. The saved Streak and Bonus are kept.
- The Furthest Stage is saved the moment a Stage is reached. A win is one yes/no value, shown on the start page in place of the Stage number. Before the first Round, neither is shown.
- "Reset progress" clears all of it and leaves settings alone.
- Older saves are migrated. Ranks above a lowered maximum are cut with no refund. A save from a newer version is left untouched, and that page cannot save progress.
- The local build has its own browser storage, so testing never touches progress on the deployed site.

### Rules this changes

- Settings are no longer snapshotted at Round start.
- The deployed page has no settings.
- A changed default no longer needs a migration.
- A save with an unexpected version is no longer replaced with an empty one.

### Replaces from earlier tickets

- "Starting Tier and the old Tier settings": the Stage length setting is a table column, and Enemy speed does not stay as one value. Starting Stage exists as a testing shortcut only.

Glossary updated: Furthest Stage. ADR 0004 is superseded and ADR 0005 covers table columns.

## Comments

- From "Starting Tier and the old Tier settings": five settings go and Stage length, opening pace and final pace are added. From "Points and the store": Total Points is discarded and Bolts start at 0. From "Shape of a Round": a Comfortable Pace setting.
- 2026-11-30. From "Balancing numbers": no Comfortable Pace, opening pace or final pace; each of 18 Stages has its own pace, length, Mini-boss count and Enemy speed (decide which are settings, and how one Stage length setting fits lengths that grow). Today there are six Stage colours. The Furthest Stage is saved between Rounds. Enemy speed saved today is one number.
- 2026-11-30, agreed with the owner over four rounds; the owner confirmed the whole summary. The Settings page is a tool for playtesting, compiled in with compiler pragmas by a build flag in a second local build target; the deployed page uses the defaults in code and ignores stored settings, and Reset progress moves to the start page. Every balance number is a setting (18 Stages as a table, one description per column; 18 Stages, 4 Charge Levels, 3 shown Words and 3 Waves stay fixed); Starting Lives, Grace Period and Streak group size stay, Extra spawn distance goes, Enemy speed becomes a Stage column; new Starting Stage and saved Bolts shortcuts. A diff summary tops the page; defaults move into one data file with a "Copy defaults file" button; only differences from defaults are stored, ADR 0004 and its migrations are replaced and today's saved settings discarded. A panel on the game page pauses the Round and changes apply to it: next time read, nothing rebuilt, Starting Lives and Starting Stage next Round, no burst of overdue spawns. New animation times stay fixed (Shot duration default 0.3). Saved progress: Furthest Stage saved when reached, a win saved; Reset progress clears everything; older saves migrate, ranks above a lowered maximum are cut without refund, a newer save is left untouched.
