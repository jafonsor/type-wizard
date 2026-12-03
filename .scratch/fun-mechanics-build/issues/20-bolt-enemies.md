# 20: Bolt Enemies

**What to build:** Some Enemies award Bolts instead of Points. Bolts are kept between Rounds.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 7, 16, 18)

**Blocked by:** 17 (Winning screen and Round Summary), 19 (The other three Upgrades)

**Status:** done

- [x] 4 Enemies per Stage, each taking the place of an ordinary spawn, show a hex nut; never a Mini-boss, Boss or Extra Enemy
- [x] A Bolt Enemy awards what it would have given in Points as Bolts, More Points included, with its own fraction carried over; a Typo does not remove its mark
- [x] Hex nuts fly to the Player, one per whole Bolt, and the HUD Bolt count at the top left follows them
- [x] Bolts are saved the moment they are earned, so losing or leaving keeps them
- [x] The Round Summary shows the Bolts earned
- [x] The number per Stage is a setting, and the saved Bolts can be edited as a testing shortcut of the local build
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec section 17. Ranges are the agent's choices (the spec gives defaults only).

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Spawning | `boltEnemies` | Bolt Enemies per Stage | 4 | 0 to 100 | 0 turns Bolt Enemies off; 100 is far past any Stage's spawns | How many Enemies of each Stage award Bolts instead of Points, each in place of an ordinary spawn at a random moment. |
| Testing shortcuts | `savedBolts` | Saved Bolts | 0 (not in the defaults file) | 0 to 1,000,000,000 | the save's own count ceiling | Sets the saved Bolts to this number when you change it to more than 0; 0 leaves them alone. |

`boltEnemies` is read when a Stage starts (the plan is made then; a change mid-Stage waits for the next Stage). `savedBolts` is never read by a Round: the Settings page or panel of the local build writes it into the saved progress when an edit takes it above 0 (`Game.Settings.savedBoltsSet`, `Frontend.Page.boltsSet`). Settings read from storage never write the save, and 0 or a reset leave the saved Bolts alone.

### Where things are

- **Marking** (`Game.State.Stage.planBolts`, `boltDue`; `Game.State.Spawn.spawnOne`): at the Stage's start, `boltEnemies` random moments in the Wave time (`boltPlan`), uniform from 0 to the Wave time less three spawn gaps; the first ordinary paced spawn after each moment is the Bolt Enemy (`enemyBolt`). A due Mini-boss goes first and leaves the moment for the next ordinary spawn; Mini-bosses, Bosses and Extra Enemies are never marked. The plan draws from a split-off copy of the generator, so a seed's Words, places and spawn count are the same with or without Bolt Enemies (only the Points of old recorded Rounds change).
- **Award** (`Game.State.Score.payWord`): the same `(1 + Bonus) x (1 + 0.2 x ranks)` as Points, into `roundBolts`, with its own exact remainder `boltsRemainder`; `roundPoints` and `pointsRemainder` are untouched. The Kill and the Streak count as any Kill.
- **Nuts**: `kaBolt` on the Kill record, one gold hex nut (`Game.Scene.Hull.hexNut`) per whole Bolt, flying like a Plus Sign; the HUD's Bolt count (under the Points Counter) is `boltsAtStart + roundBolts` less nuts in flight. The Enemy is a dart with a hex nut above it.
- **Saved**: `progressSave` writes `bolts = max saved (boltsAtStart + roundBolts)` at every Kill (before the nuts arrive); losing or leaving keeps them. The Round Summary has a "Bolts" row under "Points" (statistics 0.95 apart now, the Upgrades heading at -9.45).

### Decisions and questions for the owner

1. **How "4 per Stage, at random places" is guaranteed.** The number of ordinary spawns of a Stage is not known in advance (their waits depend on the Words drawn), so the plan is by moment, not by place in the sequence: a Stage gets its full number if an ordinary spawn follows each moment, which the three-gap margin makes certain unless a Stage has fewer ordinary spawns than Bolt Enemies (e.g. 100 asked for in a short Stage; then the rest are dropped, as the spec allows). Power Enemies and Comets (later tickets) will need to take an ordinary spawn that is not already marked.
2. **Saved Bolts shortcut semantics** (the spec only says "saved Bolts"): a value above 0 written on the Settings page sets the saved Bolts once; the setting does not follow the Bolts the game earns afterwards (it would show "0 -> 500" in the changes list for good). 0 is "leave alone" so "Reset all" never wipes your Bolts (Reset progress does).
3. **Save by `max`**: `progressSave` never lowers the saved Bolts, so a lower value typed into the shortcut mid-Round is overridden at the next Kill by the Round's own count. Spending (the Hangar, ticket 22) happens outside a Round.
4. **HUD Bolt count** counts from the Bolts the Round started with, not from the live save, so an edit of the save during a Round is not shown until the next Round.
5. **Looks are the agent's** (spec section 15 only says "dart with a hex nut above"): a gold hexagon with a hole, 0.9 wide, 1.05 above the Enemy's centre; the flying nuts 0.8 wide.
6. The HUD's Bolt line is placed under the Points Counter; the two Bomb places of the spec's HUD (later tickets) will need to go beside or below it.

### Review, 2026-12-03

Criteria checked against the tests, the 15 mutants (all killed; M3, M10, M13 and M14 only by the recorded-Round determinism test, not by BoltTests) and the browser notes; gates ran once (common-test 984, renderer-test 37, no warnings in our modules, check-builds passes). For the owner: the "saved Bolts" Testing shortcut sets the save once when an edit takes it above 0 and never reads it back (is that what "edited as a testing shortcut" means?); Bolt Enemies are placed by moment in the Wave time, not by ordinary-spawn index, and Power Enemies and Comets in later tickets must take an ordinary spawn not already marked; the hex nut look and the HUD's Bolt line under the Points Counter are the agent's (the Bomb places go beside or below it); the nine-cards-in-one-row question from ticket 19 is unchanged. Not driven: the local build and the winning screen with Bolts. Closing commit: Add Bolt Enemies.
