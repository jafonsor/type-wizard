# 13: Mini-bosses

**What to build:** Mini-bosses appear among a Stage's Waves: bigger diamond hulls carrying a list of Words, typed in order, slower than other Enemies and pushed back by their own Hits. Words are lowercase until ticket 14.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 5, 6, 7, 15)

**Blocked by:** 09 (Ships and stars), 10 (Eighteen paced Stages)

**Status:** done

- [x] The Stage table gains the Mini-bosses column; they are spread evenly through the Wave time, each taking the place of an ordinary spawn, and all their characters count towards the pace
- [x] Word lengths follow spec section 5; each Word is chosen when it first shows and counts for the start-letter rules, which are ignored for it only if nothing else fits
- [x] Up to 3 Words show, stacked under the hull; only the top one can take Focus or count as Visible; Tab keeps completed Words
- [x] The approach speed and the 1.6 unit Hit distance follow spec sections 4 and 6
- [x] A Hit costs one Life; the Mini-boss slides halfway to the edge of the default view over 0.3 s, keeps its completed Words and comes again
- [x] Each completed Word pays Points, adds 1 to the Streak and fires a Shot; the Kill count rises once, with the last Word
- [x] Hull, plates, core, hidden-Word squares, Draw Order, Cursor, Camera and spawn distance follow spec section 15
- [x] The stage progress strip marks each Mini-boss as it comes
- [x] A Stage does not end while a Mini-boss is alive
- [x] Mini-boss Words, the longer-Word chance and length, the approach time, the pushback share and the Hit distance are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec sections 4 and 17.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Stages (a column) | `stage<n>Minis` | Stage n Mini-bosses | 2, 3, 3, 4, 4, 4, 5, 5, 5, 5, 5, 6, 7, 7, 8, 9, 10, 11 | 0 to 100 | 0 brings none; 100 is far past what a Stage's Waves hold | How many Mini-bosses come among the Stage's Waves, each in place of an ordinary Enemy and spread evenly through them. |
| Spawning | `miniHitDistance` | Mini-boss Hit distance (units) | 1.6 | 0.1 to 10 | a Mini-boss must stop outside the Player's square; 10 is more than its spawn clearance allows to matter | How close a Mini-boss comes to the Player, centre to centre, before it Hits and is pushed back. |
| Mini-bosses | `miniBossWords` | Mini-boss Words | 2 | 1 to 20 | at least one Word to type; more than 20 is past any use | How many Words a Mini-boss carries, typed in order; each one typed pays like a Kill. |
| Mini-bosses | `miniLongerChance` | Longer Word chance (%) | 70 | 0 to 100 | a chance | The chance that a Word of a Mini-boss has more letters than the Stage's Words do; 0 keeps every one at the Stage's letters. |
| Mini-bosses | `miniLongerMax` | Longer Word, extra letters | 3 | 0 to 11 | 0 means no longer Words; the Word list goes from 3 to 14 letters, so no Stage has room for more than 11 | The most letters a longer Mini-boss Word can have above the Stage's (14 at most); each longer one is 1 to this many more. |
| Mini-bosses | `miniApproach` | Mini-boss approach time | 1.3 | 0.1 to 100 | at 0 the speed is infinite | How long a Mini-boss takes to reach the Player, as a multiple of the time typing all its letters at the Stage's pace. |
| Mini-bosses | `miniPushback` | Mini-boss pushback (%) | 50 | 0 to 100 | 0 leaves it where it was; 100 sends it to the edge | How far a Hit slides a Mini-boss back, in percent of the way from where it is to the edge of the default view. |

The ranges are the agent's choices (the spec gives defaults only). The new group is "Mini-bosses" (the spec's group is "Mini-bosses and Bosses"; the Boss settings are ticket 15's). The Mini-boss Hit distance is in Spawning beside the other Hit distance, as the spec's list has it. The Stage table's column "Minis" comes after "Letters", as in spec section 4.

When each takes hold (ticket 05's table): the Mini-bosses column when the next one falls due; Mini-boss Words, chance, extra letters and approach time at the next Mini-boss spawn (one already out keeps its Words and its speed); Mini-boss Hit distance at the next Tick; pushback at the next Hit. All are pinned in `MiniBossTests` ("settings") and listed in `LiveSettingsTests`' coverage.

### Decisions and questions for the owner

1. **Approach speed is the Stage's Enemy speed in Stages 1 to 17.** The spec's speed is `min(Stage speed, way / (1.3 * 12 * characters / P))`; at the defaults a Mini-boss spawned 40 units out has `way / time` of about 5 units/s, far above the Stage speed, so the cap decides and a Mini-boss comes as slowly as an ordinary Enemy (about 38 s from its spawn in Stage 1). That is the spec as written ("slower than other Enemies" holds only where the formula gives less), so I built it and report it: the approach time setting only has an effect where the formula is below the Stage speed (a long list, a high pace, or a large approach time). Seen in the browser: a Stage 1 Mini-boss took about 35 s to arrive.
2. **Which pace.** `P` is the Stage's table pace (`stagePaceAt`), not the pace in force through the Waves.
3. **Mini-bosses not yet spawned when the Wave time is over are dropped.** The spec has them come before the Boss, which is ticket 15's; with the paced spawns spread as they are, the last Mini-boss's moment (n / (n + 1)) is always followed by a paced spawn unless the Stage's pace is so slow that none falls due before the end. Ticket 15 should make them come before the Boss.
4. **A Mini-boss is counted as a paced spawn** (`spawnCounts`, `spawnedIn`), since it takes the place of one.
5. **Every Mini-boss touching at a Hit is pushed**, and a parked one that touches during the Grace Period is neither a Hit nor pushed until the Grace ends (the Hit then comes, and with it the push). A sliding Mini-boss is not touching.
6. **A Word of the list that cannot be drawn** (no Word of its length that is not already shown) is dropped from the list when it would show (`mbTotal` falls); at the spawn the Mini-boss is owed instead. This cannot happen with the real word list (at least 313 Words of each length).
7. **Hull art.** Pixel rows, no image: outline about two pixels thick (four along a row) in the Stage's colour, one plate for each Word starting at the top and going clockwise with a pixel gap, a completed Word's plate at 16% opacity, the core of the Stage colour mixed half with white shrinking as `0.18 + 0.26 * left`. The spec's reference (the boss prototype) also draws small wings at the diamond's sides; I left them out. The prototype's gap and dim values (0.16) were taken from it.
8. **The Cursor around a hull** has brackets the hull's height plus 0.4 (2.0), not plus 0.5 as for a square, so that their lower ends stay above the top Word, which sits 0.72 under the hull's edge as the spec says; they rest 0.25 outside its sides.
9. **Lower Words** have their plates at 45% too, and no squares or number appear for a list that shows fewer than three Words; the hidden-Word squares sit centred under the last shown Word.
10. **The dying hull** of the last Word is drawn with all but its last plate lit and a small core until the Shot arrives, then the six pieces as for any Kill; a Word that is not the last fires its Shot and Plus Signs and the Mini-boss stays.
11. **Progress strip marks** are 0.3 diamonds under the Wave segments, placed at the share of the Wave time of their moment (so a mark at a third lies on the start of the second Wave), lit once spawned. The mark of a Mini-boss that is dropped (decision 3) stays dim.
12. **The word list shapes the stand-in test lists**: the tests of Stages elsewhere (`tinyCfg`, `climbCfg`, `StageTests`, `ExtraTests`) set the Stage table's Mini-bosses to 0 so they keep their recordings; the Mini-boss rules are tested in `MiniBossTests` with a list of 3 to 14 letters.

### Verification

- Tests: `tools/check.sh --test`: common-test 774 cases (was 723, +51: 49 in `MiniBossTests`, 2 in the settings rows of `Main.hs`), renderer-test 37.
- Browser (the deployed variant of `ob-run`, headless Chrome, 1280 x 720, 1x): a Stage 1 Round with a script that cleared ordinary Enemies and left the Mini-boss. Seen and looked at (`/private/tmp/claude-501/s/226559420066/scratchpad/t13/shots/`): the diamond hull in the Stage colour with its core and the two Words under it, the second one dimmed; the Cursor round the hull; typing the top Word shows typed colours on it only; completing it dims the right-hand plate and shrinks the core, the Streak rises, a Shot and Plus Signs fly, and the Mini-boss stays with its next Word on top; completing the last Word removes it (Kill count +1); the Stage strip's two diamonds light as each spawns; a Hit at 1.6 cost one Life, the hull slid from 1.62 to 18.06 units in about 0.3 s (state trace, 50 ms samples) and kept its Words; a crop at 5x shows the pixel edges.
- Not verified in the browser: three or more Words and the hidden-Word squares (the deployed build has the 2-Word default; the local build with `miniBossWords` raised was not driven), a Mini-boss of a later Stage, a Hit on the last Life, real GPU, Safari and Firefox.

### Review, 2026-12-03

Criteria checked against the tests and browser notes in the report; gates ran once (common-test 774, renderer-test 37, no warnings in our modules, check-builds passes). No mutation checks of the decisive tests were run by the implementer. Open for the owner: (1) the approach speed is `min(Stage speed, distance / (1.3 x 12 x characters / pace))`; at the defaults the formula gives about 5 units/s, so the Stage's Enemy speed always decides and a Stage 1 Mini-boss takes about 35 s to arrive, no slower than an ordinary Enemy. Built as the spec words it; the approach-time setting only matters where the formula falls below the Stage speed. (2) Mini-bosses not yet spawned when the Wave time ends are dropped; ticket 15 must spawn them before the Boss. (3) Three or more Words and the hidden-Word squares are covered by tests only, not seen in the browser. Closing commit: Add Mini-bosses: lists of Words, hulls, pushback and a Stage table column.
