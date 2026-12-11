# Streak, Charge and menus: amendment to the fun-mechanics spec

**Status:** ready to slice into implementation tickets (assembled from the map's nine decision tickets; the owner decided each one, see [map.md](map.md))

This amends [the fun-mechanics spec](../fun-mechanics/spec.md). Where the two disagree, this amendment wins; every other rule of that spec stands. Section numbers below are the fun-mechanics spec's. Vocabulary is in [GLOSSARY.md](../../GLOSSARY.md), with the edits in section C below. The tickets in [issues/](issues/) hold the reasons and what was rejected; the prototypes in [prototypes/](prototypes/) are throwaway references for the Charge lens and the typable-word look.

Owner's problems this solves (2026-12-10): the Charge added complexity on top of keeping a Streak; Power Enemies were nearly useless and it was hard to tell which Enemy the Player was typing for.

**Out of scope:** narrow windows (the owner ruled them out; the ring's existing shrink and the AGENTS.md overlap rule for implementers stand); Comet kinds, Bombs, Bosses, Mini-bosses, the Outpost's existing items and the 18-Stage table beyond the two multipliers below.

## A. Rules that change

### A1. Crowd, not a new kind (fun-mechanics sections 2 and 4; ticket Merge or crowd, Range steps)

- No special Enemy kind. In **every** Stage, Enemy speed is multiplied by **0.6** and pace by **1.25** (more Enemies, slower), Mini-bosses and Bosses included. The table's shape is unchanged; the products are the new defaults and are for playtest.
- Stage 1 (about 25 wpm) sits at Charge Steps 1 to 2 and must be clearable with no Power.

### A2. Streak, Rhythm and Bonus (sections 2, 3, 7, 14, 16, 18; tickets Streak and Charge decision, Range steps)

- **Streak:** only data: the count of Words completed without a Typo, from 0 at each Round start. It has no effect on Points. Nothing of it is carried between Rounds or saved. The Longest Streak is still tracked and shown in the Round Summary. A Bomb Challenge's Words still add to it.
- **Rhythm (new):** a hidden progress that fills while the Player keeps typing (each correct letter within 1.5 s of the last; one full fill takes 6 s of steady typing, a setting). It keeps its value when the Charge Step rises and is cleared when the Charge Step falls. A full Rhythm pays **Bonus +N** and restarts, N growing with the Charge Step: +1 at Step 1 up to +5 at Step 20, in even groups (a setting table).
- **Bonus:** the sum of the Rhythm's payouts; added to the points of each completed Word as today (`1 + Bonus`). A Step change never costs it. It is **not** carried between Rounds and not saved.
- **Typo:** clears the Streak, the Rhythm and the Bonus. It costs the Charge nothing beyond the letter not filling it.
- **Streak Meter removed** (the ten squares above the Player). Section 7's last bullet becomes: the Streak counts completed Words; the Bonus is the Rhythm's payouts. Section 14's "adds 1 to the Streak, Longest Streak and Meter" becomes "to the Streak and Longest Streak" (a Typo in a challenge clears the Streak, Rhythm and Bonus first, as it clears the Streak today).
- Section 3 item 1: the Round carries in only the active Hangar Upgrades (not Streak, Bonus). Item 6: Streak and Bonus are no longer "already saved".
- Section 18: Streak and Bonus leave the saved progress. The start page's Streak and Bonus line goes. A save that holds them is read and the two are dropped.
- Distance Bonus: dropped (it never ships).

### A3. Charge: 20 Charge Steps (section 11; ticket Range steps)

| Part | Behaviour |
|---|---|
| Steps | 20 fixed **Charge Steps**, an empty bar is Step 1 (renamed from Charge Level) |
| Size | A Step holds **8 letters** in every Stage (no longer `0.3 × P`) |
| Speed ladder | Holding Step k needs a steady speed `T_k = 20 + 9.47 × (k − 1)` wpm: 20 wpm at Step 1 to 200 wpm at Step 20 |
| Draining | All the time, at `T_k / 12` letters per second for the Step k the fill stands in (replaces the four drain factors) |
| Filling, Frozen, Typo | As today |
| Sticky Fill | Rule unchanged (rises with the fill; holds 1 s once the fill is below it; then slides down, easing in over 0.3 s, until the two meet). The slide rate is stated in Steps per second and scaled so it feels as today |
| Charge Step | The Step the Sticky Fill's top reaches |

Because the ladder is fixed, later Stages (faster Enemies) need faster typing to reach the same Step; early Stages can be passed at low Steps.

### A4. Reach and Power values (sections 12 and 13; tickets Range steps, Range shown while typing)

- Reaches end where they did, in 20 even steps from Step 1 to Step 20: Powers (freeze, push back) **4 to 12.5** units; Comets **3 to 7.5**. Per Step: Powers +(12.5 − 4) / 19 = 0.447, Comets +(7.5 − 3) / 19 = 0.237 (the ticket's "+0.45" and "+0.24" are these, rounded; the end values rule).
- Double Points lasts **4 to 12 s** by the Charge Step at the Kill, in 20 even steps.
- The Charge Step read at the Kill, its last letter included, sets the size as today.
- **Double Points is bounded by the reach circle** (replaces the distance Bonus): while its timer runs, only an Enemy killed inside the current reach circle (Power reach at the Charge Step at that Kill, centred on the Player) has its award doubled, Bonus included. Outside it pays as normal. Jackpot (section 13) is unchanged and still stacks with it.
- Restore a Life has no reach.

### A5. Showing the range while typing (sections 12, 13, 14 and 16; ticket Range shown while typing)

This replaces section 12's "all four reaches faintly" circles and section 13's "no range is drawn before the Kill". (A Bomb Challenge's range drawing in section 14 is not touched.)

- **When:** from the first correct letter of a Power Enemy's or Comet's Word (its Focus) until the Kill, a Typo, a Tab or a Lock. Nothing is drawn before the first letter, apart from the star colour.
- **What and where:** freeze, push back, double Points: one circle around the Player, radius the current reach (following the Charge Step through the Sticky Fill). A Comet: one circle around the Comet, moving with it, radius the reach at the Charge Step. Restore a Life: no circle; its icon pulses and the empty Life slot glows while it is Focused. The circle resizes smoothly; nothing flashes.
- **Ends:** a Typo or Tab fades it out in about 0.3 s (not red; red stays for the Word). A Lock fades it out and it returns with the Focus. A Kill turns it into the existing ring burst. A Hit keeps it. A new Focus moves it. Mini-bosses and Bosses are never Power Enemies or Comets, so none carries a range.
- **Look:** at most one circle, for the Focused Enemy only: a thin ring of squares with a faint tint inside, drawn under Enemies and Words, never clipped at the screen edge.
- **Which Enemy:** each Power keeps its icon and ring colour, each Comet its icon. New: the Focused Enemy gets a thin line to the Player and its Word at full brightness; the other Enemies' Words dim to about 70% while the Player types.
- **Stars:** the background stars slowly shift hue with the reach of the current Charge Step (cool blue low, warm gold/white high), easing over about 2 s, subtle, never flickering. They follow the Charge Step even with no Power Enemy alive. The drawn circle takes the same hue.
- **Hidden until owned** (see A6): the circle and the star shift show only once the Player owns a Power with a range (`chill`, `push`) or a Comet kind.

### A6. Powers are Hangar unlocks (sections 7 (price list), 10, 12, 17, 18, 19; ticket Unlocking Power kinds in the Hangar)

- A Round has only Ordinary and Bolt Enemies until the Player owns a Power. Each of the four Powers is a separate Hangar unlock, like a Comet kind:

| Word | Item | Price in Bolts |
|---|---|---|
| `heal` | Unlocks Restore a Life | 20 |
| `chill` | Unlocks Freeze (the Power; `freeze` already unlocks the Comet kind) | 30 |
| `push` | Unlocks Push back | 40 |
| `double` | Unlocks Double Points | 50 |
| `Heal`, `Chill`, `Push`, `Double` | Switch an owned Power off or on, free; clicking the switch does the same | |

  No refunds. The whole Hangar costs **1050** Bolts (910 + 140).
- A switched-off Power never spawns. A Power Enemy appears only of an owned, switched-on kind: **2 per Stage** whatever the number of kinds owned, drawn evenly from them in shuffled sets, like Comets. A purchase takes effect at the next Round (the Hangar opens only between Rounds), Stage 1 included.
- **Shown from the first Round, owned or not:** the Charge bar, the Rhythm glow, the Bonus counter and the Streak line (the Bonus matters without Powers). This overrides the Notes of the map, which had the bar hidden. **Hidden until owned:** Power Enemies and every range display (A5) until the Player owns a Power with a range or a Comet kind.
- **Saved progress:** no gift. A save made before this change keeps its Bolts and Comet unlocks and starts with no Powers. The save gains the owned Powers and their switches, written on change; a save without them reads as none owned.
- Hangar ring: the four Upgrades stay the sides; the arc holds the three Comet kinds and the four Powers (7 cards), the ring sized as one (see D).

### A7. Buying extra Power Enemies at the Outpost (sections 9, 12, 17; ticket Buying Power Enemies during a Stage)

- **Where and with what:** the Trader Outpost only, in the Break, with Points. Nothing is bought during a Stage; no new typable word on the field.
- **Cards:** one per owned, switched-on Power kind (up to 4). One purchase adds one Power Enemy of that kind. Words: `heals`, `chills`, `pushes`, `doubles` (the plural of the Hangar's unlock word; none clashes with an Outpost word). Kinds not owned or switched off have no card.
- **When:** it spawns in the next Stage on top of that Stage's 2 regular Power Enemies. Unspent or unspawned purchases do not carry beyond that Stage.
- **Cap and price:** at most **3 extra per Break**, shared across kinds. Price rises with each bought in the same Break: **15, 25, 40 Points** (settings). At the cap the cards show `held 3/3`.
- Section 9's table gains the four rows; its limit is the cap and kind ownership. Section 12's spawn rule: 2 per Stage plus those bought.

### A8. Typable words look (section 15 (Looks), 16 (Menus); ticket Look of typable words)

One rule on every screen, clicks kept ([prototype](prototypes/06-look-of-typable-words.html), variant B):

- A typable word is in **square brackets, monospace, bright white**; typed letters turn **gold**; all other text (names, effects, stats, hints) is **dimmed**.
- The bracketed word is its own element, apart from the item's display name and the target it acts on: an item shows `[hull]`, then "Hull", then the effect, then the price.
- The Trader Outpost and the Hangar are a **circle of Enemies** around the ship, one Enemy per item, its word below it. The sprite floats about 6 px (slow sine easing, offsets out of step) along the line to the ship.
- **Buying:** typing the word (or clicking) explodes the Enemy and takes the price; about 0.7 s later it returns with its new state (rank `n/max`, next price, affordable or not; owned or maxed ones return dimmed). This replaces the card ring of section 16 and keeps the Shot from the ship to the item, as section 16's Shot bullet says.
- **Looks:** the four Powers use the Power Enemy look (dart in a ring of the Power's colour, icon above: heart, snowflake, outward arrows, ×2); the Comet kinds the Comet look (round head with the icon, trail pointing away from the ship; Shockwave violet, Freeze ice blue, Jackpot gold); the other items (Hull/Lives, Ward, Drag, Loot, Repair, Bomb) are supply pods with their own icon. The Outpost's extra-Power-Enemy cards use the Power Enemy look.
- Section 16's rule "every word on a screen starts with a different character" stands.

### A9. Costs the Player can't pay (sections 9, 16; ticket Showing costs the Player can't pay)

- **Unaffordable:** a grey, muted Enemy (sprite and `[word]` at about 40% opacity), the price line at normal brightness so the cost stays readable. The word stays typable and typed letters turn gold. No red (red stays for Typos and Lock). In Points at the Outpost, in Bolts in the Hangar.
- **Typing an unaffordable or unavailable word:** the Enemy plays a short shake error (about 0.3 s); no message, no Shot, no Typo, no sound; the word resets.
- **Other unavailable cases** (maxed rank, a Comet kind or Power already owned, `repair` with no empty Life, `bomb` with 2 held, extra Power Enemies at the cap): the Enemy returns dimmed with a label in place of the price: `maxed`, `owned`, `full`, `held 2/2`, `held 3/3`. Typing the word shakes it.
- A free switch (`Hull`, `Shockwave`, `Heal`, ...) is never muted.
- Section 9's "an item that cannot be bought says why" becomes this look plus the shake. The Outpost's message line is removed from section 16.

### A10. Continue and the end-of-Round screens (sections 2, 3, 14, 16, 17; ticket Continue and the end-of-Round screens)

- The **winning screen is removed**. After the Stage 18 Boss's Kill (1 s later, as before) the Round Summary opens directly. For a won Round it says "Round won" and shows the ring of 18 darts in the Stage colours in place of the "how it ended" line's usual text.
- The Round Summary (after a death or a win) has **one word, `continue`**, leading to the start page. Escape does the same; clicking the word does the same. **No `hangar`, `again` or `start`.** Enter does nothing on any menu.
- The Hangar is reached only from the start page (`hangar`). The start page keeps `play`, `hangar`, `settings` (local build); Escape does nothing there. The Outpost's `next` and Escape are unchanged.
- Round Summary contents: the Stages passed in a line, how it ended, the Furthest Stage, Points (all earned), Bolts earned, words per minute, Accuracy, Kills, Longest Streak, active Upgrades with Hangar and Outpost ranks. The current "Streak" line goes.
- Lines that change: section 3 item 4 ("The winning screen opens 1 s later" becomes "The Round Summary opens 1 s later"); section 2's "Enter plays again" row (Enter does nothing on any menu); the Escape bullet and the Screens table (Winning row removed); section 15's list of canvas screens (winning screen goes); section 17's fixed "1 s before a Break or winning screen" (before a Break or the Round Summary after a win); section 19 step 5 (no winning screen).

### A11. HUD (section 16, "HUD during play")

| Where | Change |
|---|---|
| Above the Player | The Streak Meter and the Bonus beside it go |
| Bottom centre | The Charge: a **scrolling lens**, a few Steps drawn large centred on the Sticky Fill's top at the middle mark, the Steps sliding under it with easing, never jolting. The gap between the Sticky Fill's top and the real fill is drawn dimmed. A thin strip shows all 20 Steps. Labelled "Charge"; the Streak line stays above it as a small line |
| Left of the Charge bar | The **Bonus counter** |
| On the current Step | A **glow** for the Rhythm, brighter the longer the Player stays; a full Rhythm flashes it and sends a `+N` flying from the Step to the Bonus counter, which rises when the `+` arrives. No second bar |

## B. Settings (section 17)

**New or changed:** Charge Step size 8; base speed 20 wpm; speed per Step 9.47 wpm; Steps 20 (fixed, not a setting); Rhythm fill 6 s, Rhythm gap 1.5 s; Bonus per Step table (+1 to +5); Enemy speed multiplier 0.6; pace multiplier 1.25; reach ends (Powers 4 and 12.5, Comets 3 and 7.5); double Points time 4 to 12 s; range circle fade 0.3 s; dim of other Words 70%; star hue ease 2 s; Hangar prices for Powers 20, 30, 40, 50; extra Power Enemy prices 15, 25, 40 and cap 3; Power Enemies 2 per Stage (as is); floating sprite 6 px; explode-and-return 0.7 s; shake 0.3 s; unaffordable opacity 40%.

**Removed:** Level size `0.3 × pace`; the four drain factors; Streak group size 10; the four reaches and four double Points times; the Streak Meter's animations.

**Fixed, not settings:** 20 Charge Steps; the 1 s before a Break or the Round Summary after a win; one Life per restore.

Every new setting gets a range and a one-sentence description (ADR 0005) as in section 17.

## C. Glossary edits

(The working tree already has the Power Enemy and Trader Outpost edits; keep them.)

- **Charge Level** renamed **Charge Step**; there are 20, not 4. **Charge**: many steps; remove "rhythm" from its _Avoid_ list. **Sticky Fill**: the lens is centred on its top; the gap to the real fill is dimmed.
- **Rhythm** added (A2). _Avoid_: Streak bar.
- **Bonus**: the Rhythm's payouts, cleared by a Typo, not carried. **Streak**: only data, not carried or saved. **Longest Streak**: unchanged. **Streak Meter**: removed. **Typo**: clears the Streak, Rhythm and Bonus.
- **Points**: no distance Bonus; the double Points Power is bounded by the reach circle.
- **Round Summary**: drop "after the winning screen" and the current Streak. **Phase** (Over): the Round Summary is shown, with no screen of its own for a won Round.
- **Hangar**: unlocks Power kinds too. **Power**: owned through the Hangar.
- Add **Focus circle** (the one drawn range, A5).

## D. Known layout work for the implementer

The Hangar's arc grows to 7 cards, and the Outpost to up to 13 (9 items + 4 extra Power Enemy cards at most); both rings still shrink as one and keep clear of the ship, the HUD's Stage line, Menu control and Charge bar, as section 16 says. No narrow-window criterion is set by this amendment.

## E. Slicing into implementation tickets

Each ticket is built from the rules above, with tests from the numbers; a ticket that changes a rule gets one decisive mutant per acceptance criterion (`tools/mutate.sh`). Order is a path through a playable game; a ticket may keep today's behaviour where a later one brings the rest.

1. **Charge Steps and the new Charge.** A3: 20 Steps of 8 letters, speed ladder and drain, rename Charge Level to Charge Step, Sticky Fill in Steps per second. Reaches and double Points time read the 20-step tables (A4 values). *Criteria:* each Step's drain equals `T_k / 12`; Step 1 starts at 0 letters, Step 20 at 152 (19 × 8); reach at Step 1 and 20 are 4 and 12.5 (Comets 3 and 7.5); double Points 4 s and 12 s; the Sticky Fill hold and slide unchanged. Blocked by: none.
2. **Streak, Rhythm, Bonus.** A2: Rhythm, Bonus by Step, Typo clears, Streak data only, Streak Meter removed, Bonus and Streak not carried or saved (read and dropped). *Criteria:* a full Rhythm pays `+N` by Step at the table's values; going up keeps Rhythm, going down clears it and keeps Bonus; a Typo clears Streak, Rhythm and Bonus; a letter gap over 1.5 s stops the fill; nothing of Streak or Bonus is written; Longest Streak counts from 0 each Round; a Bomb Challenge's Words add to the Streak. Blocked by: 1.
3. **Crowd.** A1: Enemy speed × 0.6 and pace × 1.25 in all 18 Stages. *Criteria:* the table products at Stages 1, 9 and 18; Mini-boss approach cap still applies; Stage 1 is clearable with no Power (checked by a play check, not a test). Blocked by: none.
4. **Charge HUD.** A11: the lens, the dimmed gap, the strip, the Rhythm glow, the flying `+N`, the Bonus counter, the Streak line. Shown from the first Round. Blocked by: 1, 2.
5. **Powers in the Hangar.** A6: the four unlocks and switches, Hangar total 1050, spawn only of owned, switched-on kinds (2 per Stage, shuffled sets), save gains owned Powers, existing saves migrate as none owned. *Criteria:* with no Power owned no Power Enemy spawns; a switched-off kind never spawns; 2 per Stage with 1, 2 or 4 kinds owned; prices 20/30/40/50; a purchase affects the next Round only; an old save reads with none owned. Blocked by: none.
6. **Double Points bounded by the reach circle.** A4: only kills inside the circle double. *Criteria:* a kill inside doubles Points and Bonus; just outside pays normal; stacks with Jackpot; the timer by Step. Blocked by: 1, 5.
7. **Focus circle and star hue.** A5. Hidden until a Power with a range or a Comet kind is owned. *Criteria:* the circle appears at the first correct letter and not before; radius follows the Sticky Fill's Step; fades on Typo and Tab, returns after Lock; none for Restore a Life (icon pulse instead); the Focused Word at full brightness and the others at 70%; stars shift hue with the Step with no flicker; none of these show with no Power or Comet owned. Blocked by: 1, 5.
8. **Typable-word look and the item circle.** A8: bracket rule on every screen; the Outpost and Hangar as a circle of Enemies; explode-and-return; the three looks (Power, Comet, pod). Blocked by: 5.
9. **Disabled look and shake.** A9: grey Enemy, price readable, shake, the labels `maxed`, `owned`, `full`, `held n/m`, no message line. Blocked by: 8.
10. **Outpost: extra Power Enemies.** A7: four cards, words `heals`, `chills`, `pushes`, `doubles`, 3 per Break at 15/25/40, spawn in the next Stage on top of the 2. *Criteria:* no card for a kind not owned or switched off; the price steps 15, 25, 40; the fourth purchase is refused (`held 3/3`) whatever the kind; the bought Enemies spawn in the next Stage only and do not carry; the 2 regular ones stay. Blocked by: 5, 8, 9.
11. **Round Summary with one `continue`.** A10: the winning screen removed, `continue` only, Escape the same, Enter nothing, "Round won" with the darts ring, the Streak line removed. *Criteria:* a Stage 18 Boss Kill opens the Round Summary 1 s later; there is no `again`, `hangar` or `start` word; Enter does nothing on every menu. Blocked by: 2.
12. **Settings, README and glossary.** B and C: the new settings with ranges and descriptions, the glossary edits, README text; tests of removed rules replaced. Last, after the others; it may be taken in pieces by each ticket instead. Blocked by: 1 to 11.

Tickets 1, 3 and 5 can start in any order; implementers run one at a time (AGENTS.md).

## F. Checks

- Pure rules are tested in `common/test` and `renderer/test`; a seed keeps giving a fixed game; decisive tests are checked with mutants, as AGENTS.md asks.
- Owner checks: the lens reads well at Steps 1 to 20 and never jolts; Power Enemies are now worth chasing (the owner's second problem); the circle reads without clutter; Stage 1 is clearable with no Power; the Stage speeds feel right (`0.6` and `1.25` are playtest values).
