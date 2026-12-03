# 21: Hangar

**What to build:** Between Rounds, Bolts buy permanent Upgrades in the Hangar, which can be switched off and on.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 8, 10, 16, 18)

**Blocked by:** 20 (Bolt Enemies)

**Status:** done

- [x] The Hangar opens by `hangar` from the start page and the Round Summary, and `back` or Escape returns to where it was opened from
- [x] Its cards sell ranks of `hull`, `ward`, `drag` and `loot` for 25, 60 and 150 Bolts, to their Hangar maximums (2 for `hull`), with no refunds; Bolts show under the ship, and under `hangar` on the start page
- [x] An owned Upgrade switches off and on by typing its word capitalised or clicking its switch
- [x] Active Hangar ranks apply from the next Round and add to Trader Outpost ranks; Hangar Lives start filled; Trader Outpost prices ignore Hangar ranks
- [x] Ranks and switches are saved on change; ranks above a lowered maximum are cut with no refund
- [x] The Round Summary shows active Upgrades with Hangar and Outpost ranks
- [x] Maximum ranks and prices are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-03, from the build.

### Settings

Defaults are those of spec sections 8, 10 and 17. Ranges are the agent's choices (the spec gives defaults only). The maxima are read at every input (a lowered one cuts the saved ranks at once), at `Start` (the ranks that count) and at the purchase; the prices at the purchase.

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Upgrades | `hangarLifeRanks` | Maximum Life ranks in the Hangar | 2 | 0 to 3 | 0 turns `hull` off; 3 is the number of prices there are | The most permanent ranks of Maximum Life the Hangar sells; owned ranks above it are cut, with no refund. |
| Upgrades | `hangarGraceRanks` | Grace Period ranks in the Hangar | 3 | 0 to 3 | as above | The most permanent ranks of Grace Period the Hangar sells; owned ranks above it are cut, with no refund. |
| Upgrades | `hangarSlowerRanks` | Slower Enemies ranks in the Hangar | 3 | 0 to 3 | as above | The most permanent ranks of slower Enemy movement the Hangar sells; owned ranks above it are cut, with no refund. |
| Upgrades | `hangarPointsRanks` | More Points ranks in the Hangar | 3 | 0 to 3 | as above | The most permanent ranks of More Points the Hangar sells; owned ranks above it are cut, with no refund. |
| Prices | `hangarPrice1` | Hangar rank 1 price (Bolts) | 25 | 0 to 1,000,000 | 0 is free; the top keeps the sums inside a 32-bit `Int` | What the first permanent rank of any Upgrade costs in the Hangar, in Bolts. |
| Prices | `hangarPrice2` | Hangar rank 2 price (Bolts) | 60 | 0 to 1,000,000 | as above | What the second permanent rank of any Upgrade costs in the Hangar, in Bolts. |
| Prices | `hangarPrice3` | Hangar rank 3 price (Bolts) | 150 | 0 to 1,000,000 | as above | What the third permanent rank of any Upgrade costs in the Hangar, in Bolts. |

The spec gives three prices (ranks 1, 2, 3), so the maxima stop at 3 rather than invent a price for a fourth rank (question 1).

### Where things are now

- **Rules** in the new pure module `Game.Hangar` (`rankPrice`, `verdict`, `buyRank`, `switchUpgrade`, `activeRank(s)`, `cutRanks`); the menu words and places in `Game.Menu` (`HangarMenu`, `hangarItems`, `hangarCardRect`, `hangarSwitchRect`), the state in `Game.State.Menus` (`hangarFrom`, `hangarSeq`, `hangarRanks`), the drawing in `Game.Scene.Menu.hangarNodes`.
- **Where the progress is edited.** The state edits its own `savedProgress` at once (the Hangar needs no round trip) and raises `hangarSeq`; `Frontend.Game` turns each rise into one `Save -> Save` (`hangarSaveEdit`: the Hangar's ranks and the Bolts replace the page's, everything else stays), which the page stores. A cut does the same, so it is saved too.
- **`step` takes the settings in every phase now** (the start page used to keep its own): the Hangar needs the maxima and prices there. The test that pinned an `Idle` state's `liveSettings` as untouched says so now.
- **Cut.** After every input, saved ranks above the maximum in force are cut to it, with no refund; an Upgrade left with no rank is dropped with its switch. Raising the maximum again does not give them back.
- **Active ranks** (`activeRanks`): owned, switched on, up to the maximum, taken at `Start` into `hangarRanks`. `totalRanks` (Hangar plus Outpost) is what the Grace Period at a Hit, the speed at a Tick and the award at a Kill read. Maximum Life's Hangar ranks raise `maxLives` and `lives` together (filled); the Outpost's `hull` still adds an empty Life. The Outpost's prices and limits count only its own ranks.
- **Round Summary.** Replaces ticket 19's "Bought at the Trader Outpost" block with "Active Upgrades: Hangar + Trader Outpost ranks" and a line per Upgrade with ranks, "Maximum Life: 2 + 1" (Hangar, then Outpost). A `hangar` word stands above the ship (y = 3.2); the hint line is "Type again for a new Round, hangar or start".
- **Start page.** `hangar` above the ship (y = 4.8) with "Bolts N" under it (y = 3.0); hint "Type play, or hangar" (shown with "settings" in the local build).
- **Card layout (the owner check, spec section 19).** Four cards of 9 x 10 units in one row above the ship (36.8 units wide, menu width 38), word, icon, name, effect, "Rank n of max", price or reason, and at the foot the switch (the capitalised word and a track with a knob, right when on; "Not owned" when not). "Bolts N", the title "Hangar", the hint and `back` under the ship. There is no HUD on this screen, so the cards are taller than the Outpost's 8.4. The Comet unlocks of ticket 26 (three more cards) do not fit the same row at this size: they need a second row under the ship (the room is there, y from -1 to -12, once the Bolts, title and hint lines move) or smaller cards. Screenshots (not in the repo, in `/private/tmp/claude-501/s/226559420066/scratchpad/t21/shots/`): `01-start.png` (1280 x 720), `02-hangar.png`, `03-hangar-after.png` (hull bought to its maximum, dimmed, ward and drag owned, loot not owned), `04-hangar-clicks.png`, `05-small-hangar.png` (600 x 400), `05-tall-hangar.png` (420 x 820 at 2x), `05-big-hangar.png` (1920 x 1080), `05-square-hangar.png` (1000 x 1000), `06-summary.png`, `07-hangar-from-summary.png`.

### Decisions and questions for the owner

1. **Maxima above 3.** The spec has three prices only. Rather than make up a price for rank 4, the maxima range stops at 3. Say if the Hangar should go further (and what the next ranks cost).
2. **Typing a bought-out word.** With `hull` at its maximum, typing `hull` begins `loot` at the first `l` (only buyable words are offered, so `h` does nothing) and the second `l` locks it (red); Tab drops it. This showed in the browser run; it is ticket 16's menu typing rule, not new.
3. **Switch off keeps the rank.** Buying a rank of a switched-off Upgrade keeps it switched off (spec silent); the first rank of a not-owned Upgrade starts switched on.
4. **Hangar from the Round Summary** shows the Bolts the Round earned (they are saved at each Kill) and what is bought applies from the next Round; the Summary keeps showing the Round's own ranks.
5. **The ship** is the world's, drawn at its fixed size over the Hangar: in a tall, narrow window it overlaps the foot of the cards (as the Outpost's cards did in tickets 18 and 19).
6. **Layout, text sizes, the switch's look, and the places of `hangar` on the two screens** are the agent's. The card effect for `hull` reads "+1 Life, filled" to fit the card.
7. The start page's `hangar` word uses the middle above the ship; with the local build's Settings button over the top of the start page the Furthest Stage line still overlaps it as before.

### Verification

- Tests: `tools/check.sh --test`: common-test 1029 cases (was 984, +45: `HangarTests` 37; `OutpostTests`, `MenuTests`, `DefaultsTests`, `LiveSettingsTests`, `TypingTests`, `StateTests` and `Main` adapted), renderer-test 37.
- Mutation checks (`tools/mutate.sh`, 20 mutants, one batch; M15 did not build (a missing import) and was re-run alone): all KILLED, every one by `HangarTests` (M12 also by an older test). M1 a Hangar opened from the Summary returns to the start page, M2 `back` does not close it, M3 Escape does nothing in it, M4 the first rank costs the second price, M5 one rank above the maximum can be bought, M6 a rank costs no Bolts, M7 the Hangar shows no Bolts, M8 the start page shows none, M9 a switch only switches on, M10 an unowned Upgrade has a switch, M11 a click on the switch does nothing, M12 a switched-off Upgrade still counts, M13 Hangar Lives start empty, M14 Hangar ranks do not add to the Outpost's, M15 the Outpost price counts Hangar ranks, M16 a change is not announced for saving, M17 ranks above a lowered maximum are not cut, M18 the cut never runs, M19 the Summary leaves out Hangar-only Upgrades, M20 the second price default is 61.
- Browser (the deployed variant of `ob-run`, headless Chrome, script `.scratch/fun-mechanics-build/issues/21-browser/drive.mjs`, screenshots looked at): a save with 300 Bolts and one rank of `hull`; `hangar` typed on the start page (Bolts shown under it), `hull` bought to 2 (240 Bolts, `localStorage` follows at once), `ward` and `drag` bought (190), `hull` again did nothing at its maximum, a click on the Ward switch turned it off, a click on the Drag card bought its second rank (130 Bolts), Escape returned to the start page, `back` too; the Hangar and start page at 600 x 400, 420 x 820 (2x), 1920 x 1080 and 1000 x 1000. A Round with saved ranks Maximum Life 2 (on), Grace Period 1 (off) and More Points 3 (on): 5 Lives of 5 at the start, the hook's `hangarRanks` {maxLife 2, morePoints 3}; lost with no typing; the Round Summary listed "Maximum Life: 2 + 0" and "More Points: 3 + 0"; `hangar` from it opened the Hangar, `Hull` switched Maximum Life off, Escape returned to the Summary; `again` started a Round with 3 Lives (the switched-off rank gone). No console errors.
- Not driven: the local build and a lowered maximum (the deployed build ignores settings; the cut is covered by tests only), the Round's effect of Grace Period, slower Enemies and More Points ranks from the Hangar in a browser (tests only), the Comet unlocks (ticket 26).

### Review, 2026-12-03

Criteria checked against `HangarTests` and the report's browser notes; 20 mutants, all killed (M15 re-run alone after a build error). Gates ran once (common-test 1029, renderer-test 37, no warnings in our modules, check-builds passes). For the owner: Hangar maxima are limited to 0..3 because the spec gives three prices (say if the Hangar should go further); buying a rank of a switched-off Upgrade keeps it off, the first rank of an unowned Upgrade starts on (spec silent); the Round Summary block "Bought at the Trader Outpost" became "Active Upgrades" with "Hangar + Outpost" lines; hint wording on the start page and Summary is the agent's; four cards in one row fit, but the three Comet cards of ticket 26 need a second row or smaller cards, and in a tall narrow window the ship overlaps the card feet. Hint and Hull-card text were shortened after the screenshots were taken. Not verified in a browser: the local build, a lowered maximum, Grace Period / slower Enemies / More Points from Hangar ranks (tests only). Closing commit: Add the Hangar.
