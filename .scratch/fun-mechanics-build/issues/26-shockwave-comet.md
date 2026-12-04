# 26: Shockwave Comet

**What to build:** The first Comet kind end to end: unlocked in the Hangar, bought in the Trader Outpost, and flying in with a Word of symbols whose Kill pushes the Enemies around it away.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 4, 5, 9, 10, 13, 15)

**Blocked by:** 14 (Capitals), 21 (Hangar), 25 (Bombs)

**Status:** done

- [x] `shockwave` unlocks for 40 Bolts, then costs 30 Points once per Round, then sells up to 3 ranks at 20 plus 10; a locked kind's card says why it cannot be bought
- [x] From the next Stage, 2 Comets per Stage take the place of ordinary spawns; never a Power or Bolt Enemy
- [x] A Comet carries 3 to 5 of the symbols of spec section 5, which the key shim reports and the start-letter rules treat as letters; symbols count for Streak, words per minute, Accuracy and Charge
- [x] It flies at twice the Stage's Enemy speed (slower-movement ranks apply); touching the Player removes it, costing a Life outside the Grace Period
- [x] Its Kill pays, then pushes every Enemy in reach 4 units (plus 2 per rank) away from the Player; reach is set by the Charge Level and shown only by a burst; a Typo removes effect and icon
- [x] A bombed Comet gives Points and no effect
- [x] The violet head, trail, icon and burst follow spec section 15
- [x] The Comet numbers and prices are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

### Settings for the owner to review (spec section 17 defaults)

| Key (group) | Label | Default | Range | Why the ends | Description |
|---|---|---|---|---|---|
| `cometsPerStage` (Spawning) | Comets per Stage | 2 | 0 to 100 | 0 turns Comets off; 100 is the Power Enemies' top | How many Enemies of each Stage after a Comet kind is bought are Comets, each taking an ordinary spawn not marked otherwise. |
| `cometSpeed` (Comets) | Comet speed (times the Stage's) | 2 | 0 to 20 | 0 is a parked Comet; 20 is far faster than any Stage | How fast a Comet flies at the Player, as a multiple of the Stage's Enemy speed; slower-movement ranks apply to it as well. |
| `cometSymbolsMin` (Comets) | Comet Word symbols, fewest | 3 | 1 to 20 | at least one symbol (the first starts the Word); 20 is as long as a Word can be drawn | The fewest symbols a Comet's Word can have; each Comet has a random number of symbols from this to the most. |
| `cometSymbolsMax` (Comets) | Comet Word symbols, most | 5 | 1 to 20 | as above | The most symbols a Comet's Word can have; set below the fewest, the two swap places. |
| `cometReach1` (Comets) | Comet reach, Charge Level 1 (units) | 3 | 0 to 100 | 0 reaches nothing; 100 covers any field | How far from where a Comet is killed at Charge Level 1 its effect reaches, centre to centre. |
| `cometReach2` (Comets) | Comet reach, Charge Level 2 (units) | 4.5 | 0 to 100 | as above | How far from where a Comet is killed at Charge Level 2 its effect reaches. |
| `cometReach3` (Comets) | Comet reach, Charge Level 3 (units) | 6 | 0 to 100 | as above | How far from where a Comet is killed at Charge Level 3 its effect reaches. |
| `cometReach4` (Comets) | Comet reach, Charge Level 4 (units) | 7.5 | 0 to 100 | as above | How far from where a Comet is killed at Charge Level 4 its effect reaches. |
| `shockwavePush` (Comets) | Shockwave push (units) | 4 | 0 to 1000 | 0 pushes nothing; the top is the Push back Power's | How many units a Shockwave Comet slides each Enemy in its reach away from the Player, with no ranks bought. |
| `shockwaveStep` (Comets) | Shockwave push per rank (units) | 2 | 0 to 1000 | as above | How many more units each rank of Shockwave bought this Round adds to the push. |
| `cometRanks` (Comets) | Comet ranks at the Trader Outpost | 3 | 0 to 9 | 0 sells the kind but no ranks; 9 is as many as the Outpost's Upgrades' ranks table | The most ranks of a Comet kind a Round buys at the Trader Outpost, once the kind itself is bought. |
| `cometKindPrice` (Prices) | Comet kind price (Points) | 30 | 0 to 1000000 | 0 is free; the top is the other prices' | What a Comet kind costs at the Trader Outpost, in the Round's Points, once a Round, after it is unlocked in the Hangar. |
| `cometRankPrice` (Prices) | Comet rank price (Points) | 20 | 0 to 1000000 | as above | What the first rank of a Comet kind costs at the Trader Outpost, in the Round's Points. |
| `cometRankStep` (Prices) | Comet rank price step (Points) | 10 | 0 to 1000000 | 0 is a flat price | What each rank of that Comet kind already bought this Round adds to the price of the next one. |
| `cometUnlockPrice` (Prices) | Comet unlock price (Bolts) | 40 | 0 to 1000000 | 0 is free; the top is the other prices' | What unlocking a Comet kind costs in the Hangar, in Bolts. |

The reaches 3 / 4.5 / 6 / 7.5 are the spec's section 17 numbers for the Shockwave effect, and they are not the Push back Power's reaches. All descriptions are one sentence of at most 125 characters (the settings test checks it).

### Where things are

`Game.Comet` (kinds, symbols, Word, reach and push, burst), `Game.State.Stage` (`planComets`, `cometDue`), `Game.State.Spawn` (`placeComet`), `Game.State.Score` (`fireComet`, `pushAway`, the Typo that spoils), `Game.State.Hits` (`sweepComets`), `Game.State` (`isKeystroke` in the Fighting key rule), `Game.Outpost` and `Game.State.Menus` (the card, `NotUnlocked`, `buyItem ShockwaveItem`), `Game.Hangar` (`unlockComet`), `Game.Menu` and `Game.Scene.Menu` (both Comet cards and the layouts), `Game.Scene.Hull.cometNodes`, `Game.Scene.World` (`bodyOf`, `burstNodes`), `Game.Scene.Paint` (colours), `static/src/js/keys.js` (the symbols). README section "Comets".

### Decisions and questions

- Layout (owner's instruction: Comet cards in the Hangar and the Outpost, no overlap at narrow windows, no redesign beyond need). The Outpost's row is now seven cards (menu 64.2 wide, scaled by `menuScale`), anchored as the Bomb ticket's two groups are, so a narrow window shrinks it away from the ship; Freeze and Jackpot will make it nine. The Hangar gets a second row of Comet cards (9 x 6.8, centred) below the ship, since the Upgrade row above it could not take them. To make room, `back` moved to the left of the title row, the Bolts to its right, and the hint under it; the upper and lower groups are anchored by their own edges like the Break's. `CometTests` check at eight aspects that no card, text or the ship overlaps another and that a click lands on the card drawn there. This is a layout change the owner will judge.
- Plan: a Comet moment waits for the next ordinary spawn when a Bolt or Power Enemy, a Mini-boss or the Boss takes the spawn; the plan draws from a split-off generator so a Round without Comets is the same as before. The moments stop 9 spawn gaps before the end of the Waves (Power 6, Bolt 3).
- Stage 1 of a Round has no Comets whatever the Bolts (a Comet kind can only be bought in a Break); "from the next Stage" is read as the Stage after the purchase.
- A Comet touching the Player is removed even in the Grace Period (it costs no Life then). The ticket says "costing a Life outside the Grace Period"; question for the owner: should a Comet in the Grace Period pass through instead?
- The reach is measured from the Comet's death place, not from the Player; the effect fires after the last letter, at the Charge Level including it. The push reuses Push back's slide (a Mini-boss's own slide gives way, a Boss is pushed too). Question: should a Boss or Mini-boss resist?
- A Typo spoils the Comet for good (grey, no icon, no effect, no burst); its Kill still pays.
- The burst lasts 1.5 s (fixed, not a setting) and the ring grows over the first third of it.
- The Comet's first symbol follows the start-letter rule: no symbol starts more than two carried Words. With all 13 taken by two Words each (never in play) no Comet spawns and the moment waits.
- The Hangar's unlock card is the only place a Comet is unlocked; the card says "Unlocked" afterwards and has no switch.
- Symbols are Keystrokes only in the Fighting phase; menu words, Bomb Challenges and Tab are unchanged. `Frontend.Game.keyInput` needed no change, because it already maps any one-character name to a Key.

### Verification

- `tools/check.sh --test` and `tools/gates.sh t26`: common-test 1257 cases (baseline 1194; 63 new, in `CometTests` and the amended rows), renderer-test 37, no warnings in our modules, `check-builds.sh` passes.
- Mutation batch (`tools/mutate.sh`, 22 mutants, one per criterion): all KILLED. M8 (a Comet taking a Bolt or Power spawn) first SURVIVED and I added the "many Comets with many Bolt and Power Enemies" row, which kills it; M22 first reported INVALID (two matches) and was re-run alone with a longer `old`, KILLED. The others: unlock price, kind price, rank step, rank limit, locked kind buyable, Comets planned with nothing bought, one Comet too many, symbol set, symbols not Keystrokes, speed multiple, slower ranks, touching Comet stays, no removal in the Grace Period, reach ignoring the Charge Level, push ignoring ranks, push toward the Player, a Typo not spoiling, a spoiled Comet firing, a bombed Comet firing, no burst, no grey, and the Hangar card over the ship.
- Key shim: `keys.js` run on a fake `window` in node (`t26/keys-test.js`): the thirteen symbols, `a` and `Z` are reported as typed, `1 *;'@` as "Other", and `/` and `'` get `preventDefault`.
- Browser (headless Chrome, ob-run's page at localhost:8000, script `t26/drive.mjs`, screenshots under `/private/tmp/claude-501/s/226559420066/scratchpad/t26/shots` and `shots-run*`): in the Hangar `shockwave` unlocked for 40 Bolts (100 to 60 in the page and the stored save, "Unlocked" afterwards, typing it again does nothing); the Hangar at 1280x720, 900x500, 600x400, 420x820 and 1000x1000 keeps the Comet card clear of the ship and the Upgrade cards (`03-hangar-*.png`); a Round to the first Break showed the seven-card Outpost with "Unlock in Hangar" absent once unlocked and `shockwave` at 30 Points (`04-break-outpost.png`, `04b-break-600x400.png`, `04c-break-420x820.png`); `shockwave` bought (Points 49 to 19, `cometsBought` `[{Shockwave, 0}]`); Stage 2's plan had two Comets (moments 1.9 and 12.8 s, 15.3 and 16.5 s and so on); a Comet flew in with a violet head, icon and fading trail and a 3 to 5 symbol Word (`.?/`, `(,:`, `+%+=!`, `?!(%+`); typed through the shim (the Focus brackets, `06b-comet-focused.png`); its Kill paid, left a burst ring of radius 4.5 at Charge Level 2 and 6 at Level 3 (`08-burst.png`); after a Typo it turned grey with no icon (`07-comet-spoiled.png`, `spoiled` true) and its Kill paid with no burst; one Comet reached the Player and a Life went (3 to 2) with the Comet gone.
- Not seen in the browser: an Enemy being pushed. In the five Kills I made no Enemy was inside the reach of 4.5 units at the moment (the Kill at 4 units from the Player sets the reach there), so `pushed` stayed empty; the push is covered by `CometTests` (distances, direction away from the Player, ranks, Charge Level, edge of the reach, Mini-boss) and by mutants M15 to M17.
- Layout notes from the screenshots: at 16:9 the seven-card Outpost row is scaled to the window's width (64.2 units into 46.2), so the cards touch both screen edges, as the six-card row did at its fit; `shockwave` (9 letters) is drawn smaller to fit its 9 unit card (`fitWordHeight`). The Hangar's Comet card sits below the ship, `back` top left of the bottom title row.

### Review, 2026-12-06

Criteria checked against `CometTests` (63 new cases) and the browser notes; 22 mutants, all killed (M8 after a new row, M22 re-run after an invalid mutant). Gates ran once (common-test 1257, renderer-test 37, no warnings in our modules, check-builds passes). For the owner: layout: the Outpost is now a seven-card row 64.2 units wide that touches both screen edges at 16:9; the Hangar has a second row of Comet cards below the ship, with `back`, Bolts and hint moved to the title row; `shockwave` is drawn smaller to fit its card. Product questions: a Comet touching the Player is removed even in the Grace Period, where it costs no Life (should it pass through?); should a Boss or Mini-boss resist the push (today it reuses Push back's slide and cancels a Mini-boss's own slide)?; the unlock card has no switch. Choices: Stage 1 never has Comets; a Comet moment waits for the next ordinary spawn; burst lasts 1.5 s and is fixed; symbols are Keystrokes only while Fighting. Not seen in a browser: an Enemy actually being pushed (tests only). Closing commit: Add the Shockwave Comet.
