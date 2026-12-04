# 19: The other three Upgrades

**What to build:** The Trader Outpost also sells a longer Grace Period, slower Enemies and more Points.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 8, 9)

**Blocked by:** 18 (Trader Outpost with Lives)

**Status:** done

- [x] `ward`, `drag` and `loot` have cards and follow the prices and maximum ranks of spec sections 8 and 9
- [x] Each Grace Period rank adds 0.25 s; each slower-movement rank takes 4% off every Enemy's speed, Mini-bosses and Bosses included, ranks adding up; each More Points rank adds 20%
- [x] Points fractions carry over within the Round, exactly: five awards of 1.2 pay 6
- [x] There is one Plus Sign per whole Point, and the Points Counter follows them
- [x] The Round Summary lists all bought ranks
- [x] The per-rank values, maximum ranks and prices are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec sections 8 and 17. Six new settings in the Upgrades group (the Prices group is unchanged: `upgradeRankPrice` and `upgradeRankStep` are shared by the four Upgrades, each counting its own ranks bought). Ranges are the agent's choices (the spec gives defaults only). All are read at use, as spec section 17 says for strengths and prices: the per-rank values at the Hit (Grace Period), at the Tick (slower movement) and at the Kill (More Points); the limits at the purchase; what was bought keeps counting.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Upgrades | `gracePerRank` | Grace Period per rank (s) | 0.25 | 0 to 60 | 0 makes a rank do nothing; 60 s a rank is far past any use (the Grace Period's own range ends at 3600) | How many seconds one rank of Grace Period bought at the Trader Outpost adds to the Grace Period after a Hit. |
| Upgrades | `outpostGraceRanks` | Grace Period ranks at the Trader Outpost | 5 | 0 to 99 | 0 turns `ward` off; 99 is the save's rank ceiling | How many ranks of Grace Period a Round can buy at the Trader Outpost; they last the Round. |
| Upgrades | `slowerPerRank` | Slower Enemies per rank (%) | 4 | 0 to 100 | 0 does nothing; at 100 one rank stops every Enemy (the factor never goes below 0) | The percent one rank of slower Enemy movement takes off every Enemy's speed, Mini-bosses and Bosses too; ranks add up. |
| Upgrades | `outpostSlowerRanks` | Slower Enemies ranks at the Trader Outpost | 5 | 0 to 99 | as above | How many ranks of slower Enemy movement a Round can buy at the Trader Outpost; they last the Round. |
| Upgrades | `pointsPerRank` | More Points per rank (%) | 20 | 0 to 1000 | 0 does nothing; 1000 is ten times the award per rank | The percent one rank of More Points adds to every award of Points; ranks add up and fractions carry over in the Round. |
| Upgrades | `outpostPointsRanks` | More Points ranks at the Trader Outpost | 5 | 0 to 99 | as above | How many ranks of More Points a Round can buy at the Trader Outpost; they last the Round. |

### Where things are now

- **Rules** in `Game.Outpost`: `Item` is now `Hull | Ward | Drag | Loot | Repair`; `price`, `verdict`, `ranksOf` and `rankLimit` treat the four Upgrades alike (the price counts the ranks of that Upgrade only), and `graceExtra`, `slowFactor` and `pointsFactor` say what the ranks are worth, in one place the Hangar's ranks (ticket 21) can add to. The state keeps `graceRanks`, `slowRanks`, `pointsRanks` (cleared with the Round).
- **Grace Period**: `graceLength` at a Hit is `gracePeriod` plus 0.25 s per rank (read at the Hit; one running keeps its length).
- **Slower movement**: `Game.Enemy.advance` multiplies the speed of every Enemy by `slowFactor` (1 minus 4% per rank, never below 0): the Stage's speed, and a Mini-boss's or Boss's own speed (so their approach takes longer by the same share). A Mini-boss's pushback slide is not slowed (it is not an approach).
- **More Points**: `payWord` (every completed Word, list Words included) awards `(1 + Bonus) x (1 + 0.2 x ranks)` as an exact `Rational`; `pointsRemainder` carries the part not paid and the whole part goes to `roundPoints`. There is one Plus Sign per whole Point paid (none for a Kill that paid 0), so the Points Counter follows them as before. The remainder is the Round's (0 at `Start`, kept over Stages, not touched by spending). The doubling Powers and the Bolts remainder belong to later tickets.
- **Round Summary** lists every bought rank: under the six statistics a muted "Bought at the Trader Outpost" and a line each for "Maximum Life xN", "Grace Period xN", "Slower Enemies xN" and "More Points xN" (only those above 0, two columns). The stat lines are 1.05 apart now (were 1.3) to make room; the hint line moved from y = -12.3 to -12.6. This replaces ticket 18's single "Bought: Maximum Life xN" line (`Game.Summary.upgradesBought`).
- **Cards.** Five cards of 9 x 8.4 units (the width as in ticket 18, the height cut from 9 so a row clears the HUD's Points Counter and the ship's meter), 0.2 apart, in ONE ROW above the ship, in the order hull, ward, drag, loot, repair, the middle one over the ship (row 45.8 units wide, so the Break's menu width is now 46; the HUD is 26 units tall, 46.2 wide at 16:9). Under the ship, top to bottom: Lives, Points, "Stage N cleared", the hint ("Type a card's word to buy, or next for Stage N") and `next`. Ward's icon is the ship's square blinking (filled, outlined, filled), drag's a dart with "<<", loot's three gold "+1". The hint line no longer names the words.

### Decisions and questions for the owner

1. **Card arrangement (the owner check, spec section 19).** The view is 26 units tall, so two rows of 9-high cards do not fit with the ship between them, and the ring or grid the spec's "around the ship" suggests does not work with nine. The five cards of now are one row above the ship (message, hint and `next` moved under it). Nine cards (bomb, three Comets) will not fit in the same row at full size: ticket 20 and later need either smaller cards, a second row, or a different Break layout. Screenshots (not in the repo, in `/private/tmp/claude-501/s/226559420066/scratchpad/t19/shots2/`): `13-break2-after.png` (1280 x 720, a Break after Stage 2 with ranks of all four bought, all cards dimmed), `12-break2-before.png` (the same with four buyable cards, repair dimmed), `10-break1-after.png`, `11-small.png` (600 x 400), `11-tall.png` (420 x 820 at 2x), `11-big.png` (1920 x 1080), `11-square.png` (1000 x 1000), `11-narrowish.png` (1100 x 720; the menu shrinks as a whole below 46 units of width), and the Round Summary at 1280 x 720 (`15-summary.png`), 600 x 400 and 420 x 820 (`16-summary-*.png`).
2. **Narrow windows.** The cards and texts shrink with the menu, but the ship's own Meter and Lives marks (drawn by the HUD, not shrunk) then overlap the Lives line and the bottom of the cards in the tall window (`11-tall.png`). The same happened with ticket 18's two cards; not handled.
3. **A rank of slower movement is applied to the speed at each Tick**, so an Enemy out in the field slows at once when a rank is bought (in a Break nothing is out, so in practice it applies to the next Stage). A Mini-boss's or Boss's speed is the one fixed at its spawn, times the factor.
4. **Grace Period rank units.** The ranks add seconds to the Grace Period of the next Hit: 5 ranks make the default 2 s into 3.25 s.
5. **Price for Upgrades is the same setting for all four** (Prices group, ticket 18): the spec's table says "20, +10 per rank of that Upgrade bought this Round" for all of `hull`, `ward`, `drag` and `loot`; there is no price setting for each.
6. **Hint line and "Bought at the Trader Outpost"** wordings are the agent's.
7. **Rank 100% of slower movement** with 25 ranks (a setting the ranges allow) stops the Enemies at 0; the factor never goes negative (a test pins it).

### Verification

- Tests: `tools/check.sh --test`: common-test 957 cases (was 920, +37: `OutpostTests` for ward, drag and loot (prices, maxima, independence, effects), the Points fractions and the Summary of all four, the card geometry; the settings count, ranges and descriptions in `Main` and `DefaultsTests`; `LiveSettingsTests`' coverage), renderer-test 37.
- Mutation checks (`tools/mutate.sh`, 15 mutants, one batch; M14 was invalid (its text occurred twice) and was re-run alone): all KILLED. M1 `ward` stops at 4 ranks, M2 an Upgrade's price counts only the ranks of Maximum Life, M3 a Grace Period rank adds nothing at a Hit, M4 a rank is worth 0.5 s, M5 slower ranks do not add up, M6 a Mini-boss or Boss is not slowed, M7 More Points ranks compound, M8 the fraction is dropped, M9 the whole part is rounded not floored, M10 the Plus Signs ignore More Points, M11 the Summary leaves out the slower ranks, M12 `drag` buys a rank of Grace Period, M13 the Grace Period per rank default is 0.5, M14 the More Points range ends at 500, M15 the award ignores the ranks.
- Browser (the deployed variant of `ob-run`, headless Chrome, script `.scratch/fun-mechanics-build/issues/19-browser/drive.mjs` (an earlier first run, with only `loot` bought, is not kept); screenshots looked at):
  - Run 1 (Stage 1 and 2 played with a bot that types the nearest Enemy): the Break showed all five cards (`hull`, `ward`, `drag`, `loot`, `repair`, repair dimmed with "No empty Life"), typing `loot` bought it (spent 20, `pointsRanks` 1, the card said "Bought 1 of 5"), a click on the `drag` card with 15 Points did nothing ("Too few Points"), `next` started Stage 2; six Kills in Stage 2 with one rank of More Points: `roundPoints` 35 to 60 and `pointsRemainder` 0 to 0.2 (Streak 22 to 28, awards of 3 x 1.2); the Round was then lost and the Round Summary listed "Bought at the Trader Outpost" and "More Points x1".
  - Run 2: at the Stage 1 Break (41 Points) `ward` and `drag` were bought by typing (20 and 20); at the Stage 2 Break (149 Points) `ward` (30), `drag` (30), `loot` (20) and `hull` (20), the price of each rank rising by its own ranks only; in Stage 3 with 2 ranks of `drag`, a free Enemy moved at 0.964 units/s (Stage 3 speed 1.05 x 0.92 = 0.966); the first Hit after 2 ranks of `ward` left a Grace Period of 2.48 s (2 s + 0.5 s, read just after the Hit); the Round was lost and the Round Summary listed all four lines ("Maximum Life x1", "Grace Period x2", "Slower Enemies x2", "More Points x1"). No console errors in either run.
  - Not driven: the local build and its Settings page (the six new settings are covered by the settings tests only), a Mini-boss or Boss under slower movement (tests only), a Round with five ranks of each, the winning Round, a window narrower than the cards in the Summary.

### Review, 2026-12-03

Criteria checked against the tests, the 15 mutants (all killed; M11 needed a Summary test with all four Upgrades, M14 was re-run alone after an invalid first try) and the browser notes; gates ran once (common-test 957, renderer-test 37, no warnings in our modules, check-builds passes). Open for the owner: (1) the five cards now sit in one row above the ship (9 x 8.4 units, row 45.8 wide) because the 26-unit view has no room for two rows with the ship between; nine cards will not fit in that row at full size, so tickets 20 to 27 need smaller cards, a second row or another layout; (2) in a tall window the unscaled ship meter and Lives marks overlap the shrunk Lives line and cards (`11-tall.png`), as already with ticket 18's two cards; (3) the Summary now has a "Bought at the Trader Outpost" heading and up to four lines in two columns, statistics 1.05 apart. Not driven: the local build, a Mini-boss or Boss under slower movement, five ranks of each. Closing commit: Add the other three Upgrades: ward, drag and loot.
