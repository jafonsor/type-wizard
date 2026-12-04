# 22: Charge

**What to build:** A bar at the bottom of the screen fills with each correct letter and drains all the time, with four Charge Levels read from its Sticky Fill. Nothing reads the level until ticket 23.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 11, 16)

**Blocked by:** 15 (Bosses and Breaks)

**Status:** done

- [x] Filling, draining by quarter, Level size, the Sticky Fill and the Charge Level follow spec section 11
- [x] The bar holds still during a Break and stays equally full at a new Stage; it starts each Round empty; menu typing adds nothing
- [x] It is drawn as 40 squares labelled "Charge" in the Level's colour, the Sticky Fill faded, with the Streak above it and the capitals and Caps Lock lines above that
- [x] Level size, drains, hold and slide speed are settings
- [x] New or changed settings have the defaults of spec section 17; their ranges and one-sentence descriptions are listed under Comments for the owner to review
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

2026-12-04, from the build.

### Settings

Defaults are those of spec sections 11 and 17. Ranges are the agent's choices (the spec gives defaults only). A new group "Charge" (between Upgrades and Prices, as in the spec's list); all seven are read at every Tick and every correct letter, nothing is made from them (`LiveSettingsTests` lists them in `chargeKeys`, `ChargeTests` pins the readings).

| Group | Key | Label | Default | Range | Why the ends | Sentence |
|---|---|---|---|---|---|---|
| Charge | `chargeLevelSize` | Charge Level size (x pace) | 0.3 | 0.01 to 10 | 0 would divide by zero; 10 is a Level of ten times the pace in letters, far past use | How many letters one of the Charge's four Levels holds, as a multiple of the Stage's pace in words a minute. |
| Charge | `chargeDrain1` | Charge drain, Level 1 (x pace / 12) | 0.4 | 0 to 100 | 0 never drains; 100 empties a Level in a fraction of a second | How fast the lowest quarter of the Charge drains, in letters a second as a multiple of the Stage's pace over 12. |
| Charge | `chargeDrain2` | Charge drain, Level 2 (x pace / 12) | 0.65 | 0 to 100 | as above | How fast the second quarter of the Charge drains, in letters a second as a multiple of the Stage's pace over 12. |
| Charge | `chargeDrain3` | Charge drain, Level 3 (x pace / 12) | 0.9 | 0 to 100 | as above | How fast the third quarter of the Charge drains, in letters a second as a multiple of the Stage's pace over 12. |
| Charge | `chargeDrain4` | Charge drain, Level 4 (x pace / 12) | 1.15 | 0 to 100 | as above | How fast the top quarter of the Charge drains, in letters a second as a multiple of the Stage's pace over 12. |
| Charge | `chargeHold` | Sticky Fill hold (s) | 1 | 0 to 60 | 0 slides at once; a minute is longer than any Round's use | How many seconds the Sticky Fill stays put once the Charge has fallen below it, before it slides down. |
| Charge | `chargeSlide` | Sticky Fill slide (Levels/s) | 0.6 | 0 to 100 | 0 never closes the gap | How fast the Sticky Fill closes on the Charge once its hold is over, in Levels a second beyond the drain; it eases in. |

The 0.3 s ease of the slide is fixed (spec: "easing in over 0.3 s"), not a setting; so are the four Levels.

### Where things are

- **Rules** in the new pure module `Game.Charge`: the bar is kept in Levels (0 to 4), not letters, so "a new Stage leaves the bar equally full" holds by construction while a letter's weight follows the Stage's pace (`chargeRules`). `chargeAdd` (a letter), `chargeAdvance` (time; exact across quarters, the hold and the ease), `chargeLevel`.
- **State**: `GameState.charge`; filled in `Game.State.Score.correct` (every correct Keystroke on an Enemy), drained in the `Fighting` branch of `tick`. Menu typing never reaches `correct`. A Round starts empty because `startRound` builds the state afresh.
- **HUD**: `Game.Scene.Hud.chargeNodes`; the Streak line moved up to sit on it and the capitals line moved with it (the spec's order: bar, Streak, capitals). Ticket 15's note 11 (the red line above the Streak until the Charge exists) is now settled.

### Decisions and questions for the owner

1. **The second before a Break (`Cleared`) holds the Charge still too.** The spec says "Frozen: during a Break and a Bomb Challenge"; the second between the last Enemy gone and the Break is not the Break, but the Round's clock stands still in it (so words per minute leaves it out) and the field is empty. I froze the bar in both, so a Stage's last Kill does not lose a second of drain. Say if only the Break should hold it.
2. **The hold begins when the fill first falls below the Sticky Fill and is not restarted by a letter that leaves the fill still below it** (the spec: "once the fill is below it, it holds for 1 s"). A letter that lifts the fill to the Sticky Fill restarts it. After the slide has closed the gap the Sticky Fill follows the fill with no second hold, until a letter lifts the fill to it (the prototype did the same).
3. **The slide is "the drain of the quarter the fill stands in plus 0.6 Levels/s eased in"**, so the gap between the two closes at 0.6 Levels/s once eased in, whatever the quarter (the spec's "0.6 Levels per second faster than the drain").
4. **A letter weighs the Stage's table pace** (`stagePaceAt`), not the Wave-shifted pace in force at that moment (92% to 108% through the Stage), so a Level is the same number of letters all through a Stage.
5. **A fill exactly on the line between two quarters drains as the lower one; the Sticky Fill exactly on a line is the higher Level** (a Sticky Fill of exactly 1 Level is Level 2). Six letters at Stage 1 (pace 20) fill exactly one Level.
6. **Looks** (the spec gives "40 squares in the Level's colour, the Sticky Fill faded, labelled Charge"): the squares are 0.4375 wide at a pitch of 0.5625 with 0.25 more between Levels (about 23 units wide); the Level colours are the prototype's (blue, green, amber, pink); the faded Sticky Fill is the same colour at 35% alpha; the dark squares are the same colour as the Stage progress's dim segments; "Charge" sits left of the bar. All the agent's.
7. **Narrow windows** shrink the squares (down to a fifth) so the label and the bar fit; below that the label would run off the left edge (the "no overlap" test, down to a 1 to 2 window, passes).

### Review round, 2026-12-04

- The Break menu's `next` stood on the Streak line once the Streak line moved up over the Charge. Moved in `Game.Menu`: the "Stage N cleared" message from y = -6.6 to -6.1, its hint line from -8.2 to -7.7 and `next` from -10.2 to -9.5 (menu units), so `next` ends 0.1 above the Streak line's top at the default window. The menu is drawn scaled towards the centre in narrow windows, so it stays clear there. Pinned in `ChargeTests` ("in the Break, the word next stands clear of the Streak line ...", aspects 0.5 to 2.4). Seen in a screenshot at 1280 x 720: tight but not touching.
- `tools/check-builds.sh <gates>/result <gates>/result-1`: the deployed build is free of the Settings page, its panel and its button; the local build has them.

### Review, 2026-12-04

Criteria checked against `ChargeTests` (44 cases plus the Break overlap case) and the browser notes; 24 mutants, all killed (M21 after a stronger settings test). Gates ran on the final tree (common-test 1074, renderer-test 37, no warnings in our modules, check-builds passes). The `next` word overlapped the Streak line; the Stage cleared message, its hint and `next` moved up in `Game/Menu.hs` (test covers five aspects; the new test was not run against the old positions). For the owner: the bar is also frozen in the second before the Break, not only in it (spec says "during a Break"); hold and slide details are the agent's reading of section 11; looks (square size, Level colours, Sticky Fill at 35% alpha, label on the left) and the seven settings' ranges are the agent's, listed under Comments. Not seen in a browser: Caps Lock above the Streak line, narrow windows, the local build. Closing commit: Add the Charge.
