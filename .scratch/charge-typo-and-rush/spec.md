# Charge resets on a Typo, a throbbing Step border, a Speed-up that shows

**Status:** implemented (tickets 01 to 03); amendment B2 (tickets 04 to 06) from the owner's follow-up of 2026-12-11, ready for implementation

Amends [the polish-round spec](../polish-round/spec.md) (A3 Charge bar glow, A6 Spacebar speed-up) and, through it, [streak-charge-and-menus](../streak-charge-and-menus/spec.md). Where they disagree, this wins. Vocabulary is in [GLOSSARY.md](../../GLOSSARY.md), already edited for this spec.

**Out of scope:** the Bomb Challenge, the Rhythm's payout rules, Enemy pace, anything about Space beyond how a Speed-up looks and how fast Enemies and stars move.

## Decisions this rests on

- Creates no ADR. None of "hard to reverse, surprising, a real trade-off" holds for any of it.
- Depends on [ADR 0006](../../docs/adr/0006-each-stage-has-a-fixed-pace.md): the Charge's drain and the Charge Step's effects are tuned to each Stage's fixed pace, so a reset costs the same everywhere.
- Depends on [ADR 0007](../../docs/adr/0007-settings-are-a-playtesting-tool.md): the new setting and the changed default need no migration; a changed default applies at once.
- Amends no ADR.

## A. Rules that change

### A1. A Typo resets the Charge

- Every **Typo** (glossary) empties the **Charge**: the fill drops to 0 (Step 1) at once; the **Sticky Fill** stays where it was and slides down as it does when the Charge drains, so the loss shows. The lens follows the Sticky Fill as now.
- The Rhythm, Streak and Bonus clear on a Typo as before.
- A wrong letter while Locked, Tab, a key with no Focus and a Bomb Challenge (the Charge is held still there) do not reset it. A Typo on a Power Enemy's Word or a Comet's does.

### A2. The Step's border throbs

- The Rhythm's glow stays a border round the current **Charge Step**'s rectangle on the lens, and now throbs: its brightness follows a slow wave (period about 1.5 s) between dim and peak.
- The peak, and how far the border spreads, grow with the Rhythm's fill: dark at an empty Rhythm, strongest as it nears a full fill. A payout keeps its white flash. A stall still halves it; a Typo clears the Rhythm so the glow goes with it.
- More visible than today: a thicker border, a soft halo that spills outside the cell (about one border thickness, onto the neighbouring Steps and above and below the lens) in the Step's lightened colour, and a peak of full brightness (today 0.8).
- Period, thickness, halo reach and peak are live settings with the other Charge settings (`defaults.json`, Settings page).

### A3. A Speed-up shows

- Stars stream **away from the Player**, along the same lines as the idle drift, as streaks pointing along the direction of travel. The rush towards the centre goes.
- Streaks are all one thickness (the small star size); big stars are only brighter. Length grows with the star's speed (`rushStarFactor`), not with its distance from the Player. The head is on the side away from the Player, the tail trails towards it, fading to nothing in 2 or 3 steps.
- New live setting `rushStarFactor` (default 12, range 1 to 50): how many times faster stars move than the idle drift while Space is held.
- `spaceSpeedFactor` (Enemies) default goes from 2 to 3.
- The Charge's freeze frame: drawn in the Player's ring green (`rushGreen`), 0.1 units thick, fully opaque, fully enclosing the Charge's label, strip, lens and Bonus counter with a small gap, fading in and out over `chargeFade`. The bar under it stays gray. The implementer checks the rectangle against a 600x400 screenshot: today it may not enclose the Bonus counter.

## B. Tickets

1. **Typo resets the Charge** (A1): `Game.State.Score.onTypo`; tests first in `ChargeTests`/`ScoringTests`.
2. **Throbbing Step border** (A2): `Game.Scene.Hud.chargeNodes` glow, new Charge settings in `defaults.json`, README and the settings tests (`LiveSettingsTests` `chargeKeys`).
3. **Speed-up look** (A3): `starNodes` rush branch, `rushStarFactor`, `spaceSpeedFactor` default, the freeze frame in `speedUpFrame`; `SpeedUpTests`, `HudTests`.

Each ticket ends with one 600x400 screenshot of its screen, `tools/gates.sh`, and the wasm smoke at the end of the spec (AGENTS.md).

## C. Amendment (owner's follow-up, 2026-12-11)

Not grilled; the owner said the glow is good. Assumptions are marked and are the owner's to correct.

### C1. The Step border is the Rhythm's progress (replaces how A2 grows the border)

- The border round the current Step's rectangle is drawn as a progress: it grows along the perimeter, clockwise from the top-left corner, in proportion to the Rhythm's fill, and is the whole rectangle exactly when the Rhythm is full, which is when the Bonus is gained (the payout and its white flash follow, then it starts again from nothing).
- The throbbing glow and halo of A2 stay as they are (the owner likes them), drawn on the part of the border that is filled. Border thickness no longer grows with the fill (assumption: full thickness from the first pixel). A stall still halves the glow; a Typo clears the Rhythm so the border empties.

### C2. Space works on the first press

- The first press of Space starts the Speed-up, every time. The owner reports it only works when pressed twice. The cause is not known: the implementer reproduces it first (key shim in `static/src/js/keys.js`, `Game.State` `Space`/`wake`/`windowFocused`, a focused button swallowing Space, a Round just started, a stale pause) and fixes the cause, test first.

### C3. The freeze frame is round the bar only

- The green frame of a Speed-up encloses only the lens and the whole strip of 20 Steps, not the "Charge" label, the Bonus counter or the Streak line (assumption: a small gap round the lens and strip, the strip's full width). `chargeBarRect` (what the veil under Enemies uses) is not changed.

### C4. Tickets

04 Space on the first press, 05 freeze frame round the bar only, 06 border as progress. Glossary: Rhythm and Speed-up entries updated with this.
