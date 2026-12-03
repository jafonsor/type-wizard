# 18: Trader Outpost with Lives

**What to build:** A Break shows the Trader Outpost, where the Round's Points buy a higher maximum of Lives and the restore of an empty one.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 2, 7, 8, 9, 16)

**Blocked by:** 16 (Typed menus: start page and Break)

**Status:** done

- [x] The Break shows an item card around the ship for `hull` and `repair`, with word, icon, name, effect, ranks and price or why it cannot be bought; Points and Lives are under the ship
- [x] Typing or clicking an item buys it, as often as affordable; one that cannot be bought does nothing
- [x] `hull` adds one maximum Life, which arrives empty, up to its Trader Outpost maximum, at 20 Points plus 10 per rank bought
- [x] `repair` fills one empty Life, is offered only while one is empty, at 20 Points plus 10 per restore bought
- [x] Bought ranks last the Round; spent Points leave the HUD count, and the Round Summary still counts every Point earned and lists the bought Upgrades
- [x] The per-rank value, maximum ranks and prices are settings
- [x] For the owner to check: the card layout
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec sections 8, 9 and 17. Two new groups on the Settings page, "Upgrades" and "Prices" (the spec's table names both). Ranges are the agent's choices (the spec gives defaults only). All are read at the purchase (prices and strengths "at the next purchase or use", spec section 17), so a change shows on the cards at once and applies to the next thing bought; what was bought keeps its effect.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Upgrades | `lifePerRank` | Maximum Life per rank | 1 | 1 to 100 | a rank must add a Life; 100 is far past any use | How many Lives one rank of Maximum Life bought at the Trader Outpost adds; the new Lives arrive empty. |
| Upgrades | `outpostLifeRanks` | Maximum Life ranks at the Trader Outpost | 3 | 0 to 99 | 0 turns `hull` off; 99 is the save's rank ceiling | How many ranks of Maximum Life a Round can buy at the Trader Outpost; they last the Round. |
| Prices | `upgradeRankPrice` | Upgrade rank price (Points) | 20 | 0 to 1,000,000 | 0 is free; the top is far past any Round's Points and keeps the sums inside a 32-bit `Int` | What the first rank of an Upgrade costs at the Trader Outpost, in the Round's Points. |
| Prices | `upgradeRankStep` | Upgrade rank price step (Points) | 10 | 0 to 1,000,000 | as above | What each rank of an Upgrade already bought this Round adds to the price of its next rank. |
| Prices | `restorePrice` | Restore price (Points) | 20 | 0 to 1,000,000 | as above | What the first restore of a Life costs at the Trader Outpost, in the Round's Points. |
| Prices | `restoreStep` | Restore price step (Points) | 10 | 0 to 1,000,000 | as above | What each restore already bought this Round adds to the price of the next one. |

`upgradeRankPrice` and `upgradeRankStep` are shared by the four Upgrades in the spec ("Upgrade rank 20 (+10)"); only Maximum Life uses them so far (ticket 19 adds the rest, each counting its own ranks bought).

### Where things are now

- **Rules** in the new pure module `Game.Outpost` (`Item` = `Hull | Repair`, `Stock`, `price`, `verdict`, `canBuy`); the state keeps `pointsSpent`, `lifeRanks`, `restores`; `Game.State.Menus.buyItem` buys. `hull` raises `maxLives` and leaves `lives`, so the Life arrives empty. `repair` raises `lives` by one.
- **Points.** The money is `roundPoints - pointsSpent`. The HUD's Points Counter subtracts `pointsSpent` too; `RoundResult.resPoints` is unchanged (every Point earned), and a new `resLifeRanks` feeds a line "Bought: Maximum Life xN" on the Round Summary, under the statistics, only when N is above 0.
- **Cards.** `hull` left and `repair` right of the ship (9 x 9 units, centres 8.5 from the middle), each with its word (2 high), an icon of Life squares (hull: two filled and an outlined one with a plus; repair: an outlined one, ">", a filled one), the name, the effect, "Bought n of max" (just "Bought n" for repair) and the price in gold or, in red, the reason ("Too few Points", "All ranks bought", "No empty Life"). A card that cannot be bought is dimmed. "Lives n of max" and "Points n" are under the ship and `next` under them; the message moved up to y = 8 and the hint to y = 6; the menu width of the Break is 26.
- **Unbuyable items.** They are left out of the words that can be typed or clicked (`menuItems`), so their first letter does nothing at all (the ship does not turn). A click anywhere on a card counts as a click on its word.
- **Break window.** A press that is the Menu control still leaves; Escape still leaves.

### Decisions and questions for the owner

1. **Card layout (the owner check, spec section 19).** Screenshots in the scratchpad (`/private/tmp/claude-501/s/226559420066/scratchpad/t18/shots/`, not in the repo): `01-break.png` (1280 x 720, 41 Points, one Life empty: both cards buyable), `02-after-hull.png` (hull bought: 21 Points, hull too dear, repair still on offer, the new empty Life in the row under the ship), `04-more.png` (both dimmed, red reasons), `05-small.png` (600 x 400), `05-tall.png` (420 x 820 at 2x, the cards shrink to the window's width), `05-big.png` (1920 x 1080), `05-square.png` (1000 x 1000). The two cards leave room in the middle for the ship and its Lives. Ticket 19 and later add more cards (`ward`, `drag`, `loot`, `bomb`, three Comets): the plan says "around the ship", so the arrangement for nine cards (a ring or a grid) is not settled; these two are a row.
2. **Where Lives show.** The Lives marks under the ship are the field's own (small); the Break adds the text "Lives n of max". The spec says "Points and Lives under the ship"; whether the marks should be drawn larger on this screen is open.
3. **Summary line.** "Bought: Maximum Life xN" is the agent's wording; the spec's "active Upgrades with Hangar and Outpost ranks" waits for the Hangar (ticket 21) and the other Upgrades (19). Restores are not listed (a restore is not an Upgrade).
4. **A pending Plus Sign.** The money counts `roundPoints`, which rises at the Kill, while the HUD counter rises as each Plus Sign lands; in the Break they have landed (the Break opens a second after the field is empty), but a Point can be spent a moment before its sign arrives only in the second before it. Not handled.
5. **`hull` at full Lives** is offered (a new empty Life is wanted whatever the Lives are).
6. **Rank limit of 0** turns the card to "All ranks bought" at once.

### Verification

- Tests: `tools/check.sh --test`: common-test 920 cases (was 887, +33: `OutpostTests`; `MenuTests`, `DefaultsTests`, `LiveSettingsTests` (coverage) and `Main`'s counts changed for the new settings and the Break's words), renderer-test 37.
- Browser: see the report; script `.scratch/fun-mechanics-build/issues/18-browser/drive.mjs`.

### Review, 2026-12-03

Criteria checked against the tests, the 15 mutants (all killed) and the browser notes; gates ran once (common-test 920, renderer-test 37, no warnings in our modules, check-builds passes). The owner's check of the card layout (spec section 19, step 6) is still to be done: screenshots are in `/private/tmp/claude-501/s/226559420066/scratchpad/t18/shots/` (copy kept only there) and the decisions are in the Comments above. Not verified in a browser: the local build, and the Summary line "Bought: Maximum Life xN" (tests only). Closing commit: Add the Trader Outpost with Lives: the Break sells hull and repair for the Round's Points, on cards round the ship.
