# 25: Bombs

**What to build:** Bombs are bought in the Trader Outpost and fired with Enter through a Bomb Challenge on a paused field; typing it faster removes Enemies farther out.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 7, 9, 14, 16)

**Blocked by:** 24 (Freeze and push back)

**Status:** done

- [x] `bomb` costs 25 Points plus 15 per Bomb bought; at most 2 are held, shown at the top left with "Enter", and unused ones end with the Round
- [x] Firing, the pause, the Challenge and its screen follow spec sections 14 and 16; Tab does nothing, and losing window focus holds the Challenge and its clock
- [x] A Typo, even on the first key, sets the Bomb off at once at the lowest range
- [x] Challenge Words build the Streak, award no Points, count for Accuracy and words per minute, and add no Kill or Charge; they take nothing from the Word bags
- [x] The range circle follows the speed so far; the blast and its radius follow spec section 14
- [x] Bombed Enemies pay as spec section 7 says and are not Kills; a Bolt Enemy gives nothing and a Power Enemy no Power; Mini-bosses and Bosses survive
- [x] Stage clock, Grace Period, Charge and all timers hold during the Challenge
- [x] Price, number held, Challenge Words and range values are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

### Settings for the owner to review (spec section 17 defaults)

| Key (group) | Label | Default | Range | Why the ends | Description |
|---|---|---|---|---|---|
| `bombPrice` (Prices) | Bomb price (Points) | 25 | 0 to 1000000 | 0 makes Bombs free; the top is the other prices' | What the first Bomb of a Round costs at the Trader Outpost, in the Round's Points. |
| `bombStep` (Prices) | Bomb price step (Points) | 15 | 0 to 1000000 | 0 is a flat price | What each Bomb already bought this Round adds to the price of the next one. |
| `bombsHeld` (Bombs) | Bombs held | 2 | 0 to 9 | 0 turns Bombs off; 9 is as many places as the HUD draws in a row | The most Bombs you can hold at once; the Trader Outpost sells no more while you hold that many. |
| `bombWords` (Bombs) | Bomb Challenge Words | 10 | 1 to 40 | at least one Word; 40 is more than the screen holds at a readable size | How many Words a Bomb Challenge has, none twice; each completed Word adds 1 to the Streak and pays no Points. |
| `bombLettersMin` (Bombs) | Challenge Word letters, fewest | 3 | 3 to 14 | the word list's shortest and longest | The fewest letters a Bomb Challenge Word can have; each Word has a random number of letters from this to the most. |
| `bombLettersMax` (Bombs) | Challenge Word letters, most | 8 | 3 to 14 | as above | The most letters a Bomb Challenge Word can have; set below the fewest, the two swap places. |
| `bombRadiusMin` (Bombs) | Blast radius, lowest (units) | 5 | 0 to 200 | 0 reaches nothing; 200 covers any field | How far from the Player a Bomb reaches when the challenge was typed at the lowest speed or with a Typo. |
| `bombRadiusMax` (Bombs) | Blast radius, highest (units) | 26.5 | 0 to 200 | as above | How far from the Player a Bomb reaches when the challenge was typed at the highest speed; the radius grows evenly between. |
| `bombSpeedMin` (Bombs) | Challenge speed, lowest (% of pace) | 50 | 0 to 10000 | 0 is any speed | The challenge speed, in percent of the Stage's pace, at or below which the Bomb has its lowest radius. |
| `bombSpeedMax` (Bombs) | Challenge speed, highest (% of pace) | 150 | 0 to 10000 | 10000 is 100 times the pace | The challenge speed, in percent of the Stage's pace, at or above which the Bomb has its highest radius. |

### Where things are

`Game.Bomb` (Challenge, Blast, the speed and the radius), `Game.State.Bombs` (firing, keys, clock, blast), `Game.State.Score` (`bombTypo`, `bombWord`, `payBombed`, `correctBomb`), `Game.Scene.Challenge` (overlay), `Game.Scene.World` (dimming, range circle, blast ring), `Game.Scene.Hud` (Bomb places, "Enter"), `Game.Outpost` and `Game.Menu` (the card and the six-card layout). README section "Bombs".

### Decisions and questions

- Layout (owner's instruction: a Bomb card, no overlap, no redesign). Six 9-wide cards in the one row, centred over the ship, make the Break's menu 55 wide, so it scales (0.84 at 16:9). The cards group is anchored by its bottom edge (1.5 HUD units) and the lower text group by its top (-2.5), so a narrow window shrinks them without moving them onto the unscaled ship. The Points, Bolts and Bomb places of the HUD's top-left corner are left out while a Break shows (the card shows "Held n of 2", the Points sit under the ship), because the old five-card row already overlapped the Bolt line. `BombTests` "the Break's six cards" checks, at eight aspects, that no card overlaps another or the ship, all are inside the window, and that draw and click agree.
- Speed convention: correct letters after the first, over 5, per minute of the Challenge's own clock, from the first key. The brief left it open; question for the owner: should a Typo-free restart count the first letter?
- A Typo blast is at `bombRadiusMin`; with no Enemy in it, the Bomb is still spent.
- Firing needs an Enemy on the field (otherwise Enter does nothing and keeps the Bomb); question: is that wanted?
- Bombed Enemies pay 1 plus the Streak bonus read after the Challenge raised the Streak (and double Points), as a Kill would.
- The Challenge Words are lowercase, from `animRng` so the spawn generator and the bags are untouched.

### Verification

- `tools/check.sh --test`: 1194 cases, 0 failures (baseline 1140; 54 new).
- Mutation batch (`tools/mutate.sh`, 33 mutants): all KILLED (M15 first reported INVALID because I had changed the line since writing the mutant; re-run alone, KILLED).
- Browser (headless Chrome, the gates' deployed build served on port 8001 because ob-run had stopped on a Static.hs error): bought `bomb` (25 Points, then 40 for the second), fired with Enter, typed a Challenge fast (blast radius 26.5, Bolt Enemy in range gave nothing), a first-key Typo blasted at 5 units (one Enemy at 4.5 removed, 1 Point, Streak 58 to 0, one Typo counted). Screenshots in `/private/tmp/claude-501/s/226559420066/scratchpad/t25/shots/run2/` (Challenge at 420 and 600 wide, blast, Typo blast, Break at 1280 and 420 wide).

### Review, 2026-12-05

Criteria checked against `BombTests` (54 new cases) and the browser notes; 33 mutants, all killed (M15 re-run alone after an invalid mutant). Gates ran once (common-test 1194, renderer-test 37, no warnings in our modules, check-builds passes). For the owner: the Break layout changed beyond adding a card: six 9-wide cards make the menu 55 wide so it scales (0.84 at 16:9), the card group is anchored by its bottom edge and the text by its top, and the HUD's top-left Points, Bolts and Bomb places are left out while a Break shows (the card shows "Held n of 2", the Points sit under the ship); confirm at the end with all upgrades. Product questions: speed counts correct letters after the first, over 5, per minute of the Challenge's own clock, and 0 until two letters (should the first letter count?); Enter with no Enemy on the field does nothing and keeps the Bomb; a Typo blast with nothing in range still spends the Bomb; the card text is "Blasts a circle". Settings ranges and sentences are the agent's. Browser: driven against the gates' deployed build (ob-run had died); screenshots 02, 04 and 06 not individually viewed. Closing commit: Add Bombs.
