# Fun mechanics: spec

**Status:** ready to slice into implementation tickets (confirmed by the owner, 2026-12-01)

The next version of Type Wizard. A Round becomes a climb through 18 Stages that can be won, with Mini-bosses and Bosses, a Trader Outpost and a Hangar, the Charge, Power Enemies, Comets and Bombs, drawn as pixel art in space. The problem it solves: a Round feels samey, with a slow warm-up and then little change except longer Words.

Vocabulary is in [GLOSSARY.md](../../GLOSSARY.md). Where this spec disagrees with an earlier spec, the README or a ticket on [the map](map.md), this spec wins. The tickets hold the reasons and what was rejected.

## Principles

- **Training wins over fun.** An Enemy is removed only by typing (its Words or a Bomb Challenge) and every Typo counts. No source forgives a Typo, types a letter, shortens a Word, changes how often Enemies spawn, or grants or protects the Streak. The one thing bought that speeds up the Streak is the Bomb Challenge, because its Words are typed.
- The owner is the main player. Other visitors to the deployed page only need sensible defaults.
- Every number here is a starting value. The balance rests on rough [models](prototypes/18-balancing/) without Typos, Waves, Powers, Comets, Bombs or Upgrades, so play has to confirm it. How much Upgrades help in total is not set.

## Decisions this rests on

- ADR [0005](../../docs/adr/0005-every-setting-shows-its-description.md) (every setting shows its description; in a table, one per column), [0006](../../docs/adr/0006-each-stage-has-a-fixed-pace.md) (each Stage has a fixed pace), [0007](../../docs/adr/0007-settings-are-a-playtesting-tool.md) (settings are a playtesting tool; supersedes 0004), [0008](../../docs/adr/0008-fixed-view-with-blended-pixel-edges.md) (fixed view with blended pixel edges).
- ADR [0001](../../docs/adr/0001-enemies-spawn-outside-the-slide-window.md) stands, with two changes: the extra spawn distance goes, and a Mini-boss or Boss spawns with its hull and top Word outside the slide window.
- ADR [0002](../../docs/adr/0002-gentle-camera-that-reveals-the-word.md) and [0003](../../docs/adr/0003-only-visible-words-take-focus.md) stand. Of a list, only the top Word counts.

Prototypes under [prototypes/](prototypes/) are the reference for looks, each only for what section 15 names. They are throwaway code and none of it is carried into the game. Their numbers and rules are placeholders wherever this spec says otherwise.

## 1. Names

| Today | Next |
|---|---|
| Tier (3 to 8, the Word length) | Stage (1 to 18) |
| Shop (planned name) | Trader Outpost |
| Store (planned name) | Hangar |
| Total Points | removed |
| Square Player and Enemies | ship and darts |
| Dot grid | stars |

"Type Wizard", Round and every other glossary term keep their names. Code, tests, settings and the README use the new names.

## 2. Rules that change

| Today | Next |
|---|---|
| A Round ends only by losing | It is also won, by killing the Stage 18 Boss |
| Tiers advance after 100 Enemies; Tier 8 never ends | 18 Stages, each of 3 Waves and a Boss, then a Break |
| Spawn interval ramps in seconds, resetting each Tier | A fixed pace in words per minute per Stage |
| First and Last Tier are settings | Every Round starts at Stage 1 |
| One Enemy, one lowercase Word of 3 to 8 letters | Word lists, Words up to 14 letters, capitals, symbol Words |
| Case is ignored | Case must match |
| A Kill adds to the Streak and pays | Every completed Word does, including each Word of a list and of a Bomb Challenge (which pays no Points) |
| All Enemies move at one speed | Speed rises per Stage; Comets are faster; Mini-bosses and Bosses slower |
| Hits never remove or move an Enemy | A Comet is removed; a Mini-boss or Boss is pushed back |
| Lives only go down | They can be restored and their maximum raised |
| Points are banked in Total Points | Points are spent at the Trader Outpost and end with the Round; Bolts are kept |
| Nothing is bought or fired | Upgrades, restores, Comets, Bombs; Enter fires a Bomb in play |
| Enter plays again from the Round Summary | Screens are moved through by typed words |
| Settings on every build, snapshotted at Round start | Local build only, applied live |
| A changed default needs a migration | It does not |
| A save of an unknown version is replaced by an empty one | A newer save is left untouched |
| View 26 units high; web page menus | 35 units; screens drawn on the canvas |

## 3. A Round

1. A Round starts at Stage 1 with Lives filled, no Points, no Bombs and an empty Charge. It carries in the Streak, the Bonus and the active Hangar Upgrades.
2. A Stage is 3 Waves with its Mini-boss spawns, then its Boss (section 4).
3. In Stages 1 to 17, once the Boss and all other Enemies are gone (killed, bombed, or a Comet removed by its Hit), the **Break** opens 1 s later and shows the Trader Outpost. Keys are ignored during that second. Typing `next` starts the next Stage.
4. Killing the Stage 18 Boss wins the Round at once. Other Enemies still alive are discarded without Points. The winning screen opens 1 s later.
5. Losing the last Life ends the Round at any point, as today.
6. Leaving by Menu or Escape (the Trader Outpost included) abandons the Round: Points are lost; Streak, Bonus, Bolts and the Furthest Stage are already saved.

**Carried from Stage to Stage:** Lives, Points, Streak, Charge (equally full), Upgrades, bought Comet kinds and ranks, held Bombs.
**Ending at a Break:** Focus, the Grace Period, Power and Comet effect timers. The Charge holds still. The Charge bar, the double Points timer and the Round clock also hold in the 1 s `Cleared` moment before the Break.

## 4. Stages and spawning

| Stage | Pace (wpm) | Length (s) | Word letters | Mini-bosses | Boss Words | Enemy speed (units/s) | Extra letters |
|---|---|---|---|---|---|---|---|
| 1 | 20 | 35 | 3 | 2 | 5 | 1.000 | 0 |
| 2 | 27 | 40 | 4 | 3 | 6 | 1.025 | 0 |
| 3 | 34 | 45 | 5 | 3 | 7 | 1.050 | 0 |
| 4 | 41 | 50 | 6 | 4 | 8 | 1.075 | 0 |
| 5 | 48 | 55 | 7 | 4 | 9 | 1.100 | 0 |
| 6 | 55 | 55 | 8 | 4 | 10 | 1.125 | 0 |
| 7 | 62 | 55 | 9 | 5 | 11 | 1.150 | 0 |
| 8 | 70 | 55 | 10 | 5 | 12 | 1.175 | 0 |
| 9 | 78 | 55 | 11 | 5 | 13 | 1.200 | 0 |
| 10 | 86 | 55 | 12 | 5 | 14 | 1.225 | 0 |
| 11 | 95 | 55 | 12 | 5 | 15 | 1.250 | 4% |
| 12 | 105 | 55 | 12 | 6 | 15 | 1.275 | 8% |
| 13 | 116 | 55 | 12 | 7 | 15 | 1.300 | 12% |
| 14 | 128 | 55 | 12 | 7 | 15 | 1.325 | 16% |
| 15 | 142 | 55 | 12 | 8 | 15 | 1.350 | 20% |
| 16 | 158 | 55 | 12 | 9 | 15 | 1.375 | 24% |
| 17 | 178 | 55 | 12 | 10 | 15 | 1.400 | 28% |
| 18 | 200 | 55 | 12 | 11 | 15 | 1.400 | 32% |

### Waves and pace

- A Stage's **length** T covers 3 Waves of equal length and two breathers of B = 4 s. The Wave time is W = T − 2B. The spawn clock runs only in Wave time, so nothing spawns in a breather.
- With u the share of Wave time passed (0 to 1) and P the Stage's pace, the pace in force is `P × T / W × (0.92 + 0.16 u)` wpm. Over the whole length the Stage averages P.
- After a spawn of an Enemy with n characters (all Words of a list counted), the next paced spawn waits `12 × n / pace` seconds.
- Every Stage's first Enemy spawns at once, the first Stage's and each later one's.
- Once the Wave time is over, the next spawn that falls due is the **Boss**. Nothing spawns after it.
- A spawn that cannot be made for lack of a Word is owed, as today.

### What spawns

- **Mini-bosses** are spread evenly through the Wave time (the i-th of n at i / (n + 1) of it), each taking the place of an ordinary spawn. Any not yet spawned come before the Boss.
- **Power Enemies** (2 per Stage), **Bolt Enemies** (4) and **Comets** (2, once a kind is bought) each take the place of an ordinary spawn chosen at random in the Stage. Every Stage gets its full number if it has enough ordinary spawns. No Enemy is two of these.
- **Extra Enemies** (Stages 11 to 18) come on top of the paced spawns, at random moments in the Wave time, without delaying them. Each has one lowercase Word of a random 3 to 12 letters; they are drawn until their letters reach the Stage's extra share of `P × T / 12`. Never Power or Bolt Enemies.

### Movement and Hits

- An Enemy moves straight at the Player at the Stage's speed. A Comet moves at twice that speed.
- A Hit happens at 1.1 units between centres for ordinary Enemies and Comets (today's distance), 1.6 for a Mini-boss and 2.4 for a Boss. The Grace Period works as today.
- A Comet that touches the Player is removed with no effect or reward; it costs a Life unless the Grace Period is running.
- A frozen Enemy does not move and cannot Hit, even if it is touching when the Grace Period ends.

## 5. Words and typing

### Lengths

- An ordinary Enemy's Word has its Stage's letters (table); an Extra Enemy's has 3 to 12.
- Each Word of a Mini-boss or Boss is, with 70% chance, longer than the Stage's letters by 1 to 3, evenly among the lengths up to 14; otherwise exactly the Stage's letters. In Stages 10 to 18 the longer lengths are 13 and 14.
- A Bomb Challenge's Words have 3 to 8 letters.
- The word list grows from 3–8 to 3–14 letters, from the same sources and filters ([SOURCES.md](../../frontend/words/SOURCES.md)). Counts from a trial run on 2026-12-01, 38,352 Words in all: 9 letters 5,310; 10: 3,973; 11: 2,552; 12: 1,442; 13: 731; 14: 313. (Ticket 36 then excluded 120 offensive-looking Words: 38,232 in all, 9 letters 5,268; 10: 3,951; 11: 2,533; 12: 1,433; 13: 730; 14: 313. Then 11 more by the owner's decision: 38,221 in all, 9 letters 5,268; 10: 3,951; 11: 2,533; 12: 1,433; 13: 730; 14: 313.)

### Characters

- Words are lowercase a–z, except: every Word of a Mini-boss or Boss starts with a capital, in every Stage, with no off switch; a Comet's Word is 3 to 5 symbols, each drawn at random from ``! % ( ) + , - . / : = ? _``.
- Case must match exactly, so the wrong case is a Typo when Focused. Symbols count as letters do for Streak, words per minute, Accuracy and Charge. Shift alone is not a Keystroke. Space stays ignored.
- The key shim reports characters as typed (no lowercasing), those symbols included, and the Caps Lock state. Ctrl, Meta and Alt keys stay ignored: none of the symbols needs Option or AltGr on the sampled layouts. Dead keys are ignored. See [the research](research/03-symbols-and-capitals.md).

### Start letters

- A capital and its lowercase are one start letter, and a Comet's first symbol follows the same rules.
- Every shown Word of a list counts as carried. A list's Word lengths are fixed at the spawn; each Word is chosen when it first shows. If no Word of that length fits the two-per-letter limit, the limit is ignored for that Word.
- Bomb Challenge Words follow no start-letter rule and take nothing from the bags.

### Focus

- Only the top Word of a list can take Focus or count as Visible. Focus ends after each Word, as for any Word. Tab keeps the Words already completed.
- With nothing Focused, a character matches only the same case.

### Help with capitals

- When nothing is Focused, a lowercase letter matches no Visible Word, and its capital starts one, a red "HOLD SHIFT FOR CAPITALS" line shows above the Charge for 2 s. Another such press restarts the time; a Focus removes it. The press is neither a Typo nor a Keystroke. It shows every time, and nothing is saved.
- While Caps Lock is on, a red "CAPS LOCK IS ON" shows in the same place instead, during play and on menus.

## 6. Mini-bosses and Bosses

| | Mini-boss | Boss |
|---|---|---|
| Words | 2 | the Stage's column (5 to 15) |
| Hull | diamond, 2.3 × 1.6 units | hexagon, 3.9 × 3.4 units |
| Hit distance | 1.6 | 2.4 |

- Up to 3 Words of the list show; they are typed in order.
- **Approach:** it is given the speed at which reaching the Player takes 1.3 times as long as typing all its characters at the Stage's pace (`1.3 × 12 × characters / P` seconds from its spawn), and never more than the Stage's Enemy speed. The slower-movement Upgrade applies on top. The cap is wanted: at the defaults a Mini-boss or Boss comes as slowly as an ordinary Enemy, and the approach time only has an effect where the formula gives less than the Stage speed.
- **Hit:** one Life. It survives, slides to halfway between where it is and the edge of the default view on the same line from the Player, keeps its completed Words and approaches again at the same speed.
- Each completed Word pays like a Kill's Word and adds 1 to the Streak. The Kill count rises once, when the last Word removes it.
- Never a Power Enemy or Bolt Enemy. Bombs do not remove them. Powers and Comet effects act on them.
- A Boss spawns once per Stage, a Mini-boss as often as the table says.

## 7. Points, Bolts and Streak

- A completed Word on an Enemy, and each bombed Enemy, awards `(1 + Bonus) × (1 + 0.2 × More Points ranks) × 2 if a double Points Power runs × 2 if the Enemy is under a Jackpot`. The Bonus has no cap and is read after the Word has added to the Streak.
- A **Bolt Enemy** awards that amount in Bolts instead of Points. A Typo does not remove its mark. Removed by a Bomb it awards nothing.
- **Fractions** carry over: each Round keeps one remainder for Points and one for Bolts, pays the whole part of remainder plus award, and keeps the rest. The arithmetic is exact (five awards of 1.2 pay 6).
- A Power or Comet effect starts after the Kill that fires it has been paid, so it never doubles that Kill.
- One Plus Sign per whole Point; one hex nut per whole Bolt. The Points and Bolts counters rise as they land. Bolts are saved the moment they are earned, before the nuts arrive.
- Streak, Bonus, Streak Meter and Longest Streak work as today, counting completed Words.

## 8. Upgrades

| Upgrade | Each rank | Hangar ranks | Trader Outpost ranks |
|---|---|---|---|
| Maximum Life (3 to start) | +1 | 2 | 3 |
| Grace Period (2 s to start) | +0.25 s | 3 | 5 |
| Slower Enemy movement | 4% | 3 | 5 |
| More Points | +20% | 3 | 5 |

- Hangar ranks and Trader Outpost ranks add (percentages by addition, so 8 ranks of slower movement are 32%).
- Hangar ranks are permanent; Trader Outpost ranks last the Round. Hangar Lives start filled; a Life added by the Trader Outpost arrives empty.
- A switched-off Hangar Upgrade gives none of its ranks.

## 9. Trader Outpost

Shown in each Break. Items are bought with the Round's Points, by typing their word, as often as affordable.

| Word | Item | Price in Points | Limit |
|---|---|---|---|
| `hull`, `ward`, `drag`, `loot` | Maximum Life, Grace Period, slower Enemies, more Points: one rank | 20, +10 per rank of that Upgrade bought this Round | its maximum |
| `repair` | Fills one empty Life | 20, +10 per restore bought this Round | only while a Life is empty |
| `bomb` | One Bomb | 25, +15 per Bomb bought this Round | 2 held |
| `shockwave`, `freeze`, `jackpot` | The Comet kind, then its ranks | kind 30; ranks 20, +10 per rank of that kind | kind unlocked in the Hangar; 3 ranks |
| `next` | Starts the next Stage | | |

- All four Upgrades are offered at every Break. Prices ignore Hangar ranks.
- All cards always show. An item that cannot be bought says why, and typing its word does nothing.
- Menu typing counts towards no Streak, Bonus, words per minute, Accuracy or Charge, and its Typos cost nothing.

## 10. Hangar

Opened from the start page and the Round Summary. Bought with Bolts, by typed word.

| Word | Item | Price in Bolts |
|---|---|---|
| `hull`, `ward`, `drag`, `loot` | One permanent rank | 25, 60, 150 for ranks 1, 2, 3 |
| `Hull`, `Ward`, `Drag`, `Loot` | Switches an owned Upgrade off or on, free; clicking the switch does the same | |
| `shockwave`, `freeze`, `jackpot` | Unlocks the Comet kind | 40 each |
| `Shockwave`, `Freeze`, `Jackpot` | Switches an unlocked Comet kind off or on, free; clicking the switch does the same (a kind switched off is not sold in the Trader Outpost and never spawns, section 13) | |
| `back` | Returns to the screen the Hangar was opened from | |

No refunds. The whole Hangar costs 910 Bolts.

- Buying a rank of a switched-off Upgrade keeps it switched off; the first rank of an Upgrade not owned starts switched on.

## 11. Charge

One bar per Round, 4 Charge Levels, in letters. Let P be the Stage's pace, so P / 12 is its letters per second.

| Part | Behaviour |
|---|---|
| Size | A Level holds `0.3 × P` letters. At a new Stage the bar stays equally full |
| Filling | Each correct letter or symbol typed on an Enemy adds one |
| Draining | All the time, at 0.4, 0.65, 0.9 or 1.15 times P / 12 letters per second, by the quarter the fill stands in (lowest first) |
| Frozen | During a Break (from `Cleared`) and a Bomb Challenge |
| Typo | Costs nothing beyond the letter not filling it |
| Sticky Fill | Rises with the fill. Once the fill is below it, it holds for 1 s, then slides down, easing in over 0.3 s to 0.6 Levels per second faster than the drain, until the two meet. The hold starts when the fill first falls below the Sticky Fill; a fill exactly on a quarter line drains as the lower quarter |
| Charge Level | The quarter the Sticky Fill reaches; an empty bar is Level 1 |

No target speed is measured or shown. Stocking up Enemies and typing them in one go is the intended way to charge high.

## 12. Power Enemies

- An ordinary Enemy with one Word of the Stage's length, normal speed. It shows its Power by a ring and an icon. 2 per Stage; the four kinds are drawn in shuffled sets of four. The sets run on across Stages. Bolt, Power and Comet moments are uniform over the Waves less 3, 6 and 9 spawn gaps; a Bolt Enemy due at the same spawn takes it and the Power Enemy or Comet waits for the next ordinary spawn (decided in the review, kept as built).
- It gives its Power at the Kill if its Word was never mistyped. A Typo removes the Power and the mark at once. Tab keeps it. It keeps it after making a Hit. Bombed, it gives none.
- The Charge Level read at the Kill, its last letter included, sets the size.

| Power | Effect | By Charge Level 1 to 4 |
|---|---|---|
| Restore a Life | Fills one empty Life; wasted if none is empty | nothing |
| Freeze | Enemies in range stop for 4 s | radius 4, 7, 10, 12.5 |
| Push back | Enemies in range move 6 units away from the Player, off screen if it takes them there | radius 4, 7, 10, 12.5 |
| Double Points | Doubles every award (section 7) | lasts 4, 7, 9, 12 s |

- **In range** means the Enemy's centre is inside the circle around the Player at the moment of the Kill. Later arrivals are not affected.
- Freeze or double Points gained while running adds its time without getting stronger. What is left ends at the Break.
- Pushed Enemies slide over 0.3 s.
- **Reach circles:** while a freeze or push back Power Enemy is alive and still has its Power, circles around the Player show all four reaches faintly, the current Level's bright with its area tinted. They cross-fade between Levels, quickly in and slowly out. With both kinds alive, they take the colour of the nearer one's Power.

## 13. Comets

- A Comet carries 3 to 5 symbols (section 5), flies straight at the Player at twice the Stage's Enemy speed, and is never a Power Enemy or Bolt Enemy. It shows its kind by an icon.
- **Getting them:** the Hangar unlocks each kind; the Trader Outpost sells an unlocked kind and its ranks for the rest of the Round. From the next Stage on, each Stage has 2 Comets, the bought kinds drawn evenly in shuffled order. The first Stage has none. Each unlocked kind has a switch on its Hangar card: a kind switched off is not sold in the Outpost and never spawns, and a rank bought earlier in the Round stays until the Round ends.
- A Comet touching the Player is removed even in the Grace Period. Shockwave and push back move a Boss or Mini-boss like any Enemy. Freeze and push back act on every Enemy in reach, other Comets included, which keep their marks. Jackpot marks the Enemies on the field when it fires, so a later arrival is not doubled, and a Comet under an earlier Jackpot pays double for its own Kill.
- Its Kill pays as any Word's, then fires its effect, centred where it died, on every Enemy whose centre is in range. A Typo removes the effect and the icon.

| Kind | Effect | Rank 0 | Each of 3 ranks |
|---|---|---|---|
| Shockwave | Pushes each away from the Player (not from the blast) | 4 units | +2 |
| Freeze | Stops them | 3 s | +1 s |
| Jackpot | Doubles what each awards, Bolts and bombed Points included | 4 s | +2 s |

- The Charge Level sets only the radius: 3, 4.5, 6, 7.5 units. No range is drawn before the Kill; a burst shows it after.
- Jackpot and the double Points Power stack to four times. Repeating an effect adds time. What is left ends at the Break.
- No effect removes an Enemy. A bombed Comet gives Points and no effect.

## 14. Bombs

- Bought at the Trader Outpost; at most 2 held; unused ones end with the Round.
- **Firing:** Enter, during play, with a Bomb held and any Enemy on the field. Focus ends as with Tab, with no Typo.
- **Pause:** movement, spawning, the Stage's clock, the Grace Period, the Charge and all Power and Comet timers hold. Tab does nothing and there is no backing out, except leaving the Round. Losing window focus holds the challenge and its clock.
- **Challenge:** 10 random lowercase Words of 3 to 8 letters, none twice, all shown at once. Each moves to the next at its last letter, with no space. Timed from the first key to the last.
- **A Typo** (even on the first key) sets the Bomb off at once at the lowest range. Any wrong character is a Typo, a symbol or other non-letter key included; a modifier key alone is not a key.
- **Counting:** each completed Word adds 1 to the Streak, Longest Streak and Meter, so a clean challenge raises the Bonus before the blast pays; a Typo clears the Streak first. Words award no Points. Letters, Typos and time count for Accuracy and words per minute. No Kills, no Charge.
- **Range:** radius 5 units at a challenge speed of 50% of the Stage's pace or below, growing linearly to 26.5 units at 150%. Challenge speed counts the correct letters after the first, over 5 (not the Words' real length), per minute of the Challenge's own clock; it reads 0 until two letters are typed.
- **Range drawing:** drawn on the paused field while typing, as the reach circles of section 12 are: the lowest and highest radius faintly, the current one bright with its area tinted. The current radius follows the same logic as the Charge bar at the bottom of the HUD (section 11): it rises with the speed at once, and when the speed falls it holds for the Sticky Fill's hold, then slides down at its easing and rate, so the circle does not flicker. The blast uses this lagged radius as it stands at the last key, not the raw speed's.
- **Spent:** a Bomb fired is spent whatever it hits. Enter with no Enemy on the field does nothing and keeps the Bomb.
- **Blast:** removes every ordinary Enemy and Comet whose centre is in range, on screen or not. Mini-bosses and Bosses survive. Each removed Enemy pays as section 7, is not a Kill and adds nothing to the Streak. A Bolt Enemy gives nothing, a Power Enemy no Power, a Comet no effect. Play resumes at once.

## 15. Looks and drawing

### Pixels ([ADR 0008](../../docs/adr/0008-fixed-view-with-blended-pixel-edges.md))

- Every screen shows 35 units from top to bottom (a setting). A field game pixel is 0.0625 units and may cover a fractional number of screen pixels, its edges blended over one screen pixel. Everything scales with the window, with no minimum size.
- The HUD and menus use a fixed larger pixel, that of a 26-unit view (416 game pixels from top to bottom), whatever the view setting. It shrinks further only when a narrow window cannot fit a menu's width. The Lives and Streak Meter are drawn with the field.
- Ships, Words and everything else move smoothly in screen pixels.
- Each ship shape is made at start-up as images for 64 directions and tinted. A hull's plates and cores are separate images.
- Text is the Spleen 8x16 bitmap font (BSD 2-Clause; its [licence](prototypes/17-space-theme/spleen-LICENSE) ships with it): a letter is 0.5 units wide and 1 tall in the field. Spawning, Visible Words and the Camera follow the size of the drawn text.
- The start page, Trader Outpost, Hangar, winning screen, Round Summary, paused notice and HUD (Menu included) are drawn on the game's canvas. The local Settings page, its panel and button, and the "game cannot be drawn" error stay web page elements.

### The field

Reference: look D of the [Space theme prototype](prototypes/17-space-theme/index.html) with Spleen 8x16.

| Thing | Look |
|---|---|
| Background | Dark, sparse still stars fixed in the world, one layer |
| Player | White ship, blue engine, easing round to face its Focus |
| Enemy | Dart in the Stage's colour, pointing at the Player |
| Power Enemy | Dart in a ring of the Power's colour, icon above |
| Bolt Enemy | Dart with a hex nut above |
| Comet | Round head with its kind's icon, trail of shrinking squares: Shockwave violet, Freeze ice blue, Jackpot gold. After a Typo grey, no icon |
| Frozen Enemy | Ice-blue hexagon around it |
| Enemy under a Jackpot | Four gold diamonds around it |
| Shot, Plus Sign | As today, in pixels |
| Bomb | Orange ring of squares for the range; expanding rings for the blast |
| Comet burst, reach circles | Rings of squares |

- Icons, shared by Power and Comet: heart (restore), snowflake (freeze), outward arrows (push back, Shockwave), ×2 (double Points, Jackpot).
- Motion is calm: stars, flames and trails are still, nothing spins; the Power ring, Boss core and Jackpot diamonds fade in and out about every 3 s.
- Fixed times: Comet burst 1.5 s, Bomb blast ring 0.9 s, pieces of a destroyed Enemy 0.7 s, pushed slides 0.3 s.
- Six Stage colours, today's, each covering three Stages in order (Stages 1–3 the first, 16–18 the last). Colour settings stay; the dot grid's colour becomes the star colour. New art colours and all art sizes are fixed in code.
- The Hit flash, the blink in the Grace Period, the Shot colour ramp, the Streak Meter animations and the Cursor's colours stay.

### Mini-bosses and Bosses

Reference: the [boss prototype](prototypes/16-bosses/index.html) as it opens (layout A).

- Words stack under the hull on every side of the Player, no flip. The top Word is centred 0.72 below the hull's lower edge, lines about 1.1 apart; the two below are the same size at 45% opacity. Typed and Lock colours show on the top Word only.
- One small square in the Stage's colour under the third Word for each hidden Word.
- The outline is in the Stage's colour, cut into one plate per Word of the list; a completed Word dims its plate. Inner shapes are the Stage colour mixed half with white (a diamond core; a hexagon ring and core). The core shrinks as Words go, the ring fading with it; a Boss's core fades in and out.
- Draw Order: bodies below all Words; a list's Words and squares are ordered by their Enemy's distance.
- The Cursor surrounds the hull and grows with it. The Camera brings only the top Word into view. It spawns with hull and top Word outside the slide window.
- Accepted: a Boss above can cover the Player with its list, show lower Words before its top Word is Visible, and the Camera may leave lower Words off the bottom edge.

## 16. Screens

### HUD during play

Reference: layout D of the [HUD prototype](prototypes/20-hud-screens/index.html).

| Where | What |
|---|---|
| Top centre | Menu, the Stage number in its colour, Stage progress: a segment per Wave, a mark per Mini-boss, a hexagon for the Boss, each lighting as reached |
| Top left | Points (large), Bolts with the hex nut, two Bomb places, "Enter" while one is held |
| Under the Player | Lives, one mark each, empty ones outlined |
| Above the Player | Streak Meter as ten squares showing the share filled, whatever the group size; the Bonus beside it |
| Bottom centre | The Charge, 40 squares (10 per Level) in the Level's colour, the Sticky Fill faded, labelled "Charge", the Streak above |
| Above the Charge | The Caps Lock or capitals line |
| Bottom right | Running timers as icon and shrinking bar, in fixed rows (a gap stays when one is absent, rows never repack): row 0 ×2 (one bar for the longer of double Points and the longest Jackpot), row 1 snowflake (freeze, measured against 6 s). The Caps Lock line never reaches these rows |

### Bomb Challenge

The HUD gives way to the paused, dimmed field: title, the Words in two rows of five above the Player (current one marked, typed letters green), the range circle, words per minute under it, and "A Typo sets it off at the lowest range" at the bottom.

### Menus

- Moving between screens and buying is by typed word; clicking a word or item card does the same, on every menu.
- Every word on a screen starts with a different character (case counts). From the first one the ship turns to that word. Each menu has a line saying what to type. A wrong letter shows red; Tab drops a half-typed word. Enter does nothing on menus.
- Escape: nothing on the start page; `back` in the Hangar; abandons the Round in the Trader Outpost; leaves to the start page from the winning screen and Round Summary.

| Screen | Shows | Words |
|---|---|---|
| Start page | The 18 Stages in a line with the Furthest Stage (gold once won, absent before the first Round), the title around the ship, Bolts under `hangar`, Streak and Bonus, "Reset progress" (two clicks, no word) | `play`, `hangar`, `settings` (local build only) |
| Trader Outpost | A card per item in a ring round the ship: word, icon, name, effect, ranks, price or why not; Points and Lives under the ship | section 9 |
| Hangar | The same ring of cards, switches on owned Upgrades, Bolts in the title row under the ship | section 10 |
| Winning | "Round won", the ship ringed by 18 darts in the Stage colours | `summary` |
| Round Summary | The Stages passed in a line, how it ended, the Furthest Stage; Points (all earned, spent ones included), Bolts earned, words per minute, Accuracy, Kills, Longest Streak, Streak; active Upgrades with Hangar and Outpost ranks | `again`, `hangar`, `start` |

- The ring (the Trader Outpost's and the Hangar's cards): two cards down each side of the ship and the rest in an arc over it. In the Trader Outpost the four Upgrades' cards are the sides (`hull` and `ward` on the left, `drag` and `loot` on the right, the first of each pair on top) and the other five the arc; in the Hangar the four Upgrades' cards are the sides and the Comet kinds' cards the arc. `back`, Bolts and the hint stay in the title row under the ship, and the Trader Outpost's Points, Lives, message, `next` and hint under it too. The ring never touches the ship, its Streak Meter or Lives, the HUD's Stage line, Menu control, Charge bar or Streak line, or another card, at any window: it shrinks about the ship as one (cards at most 0.68 of full size in the Trader Outpost, so that its lower side cards stay above the HUD's Charge bar and its label) and keeps clear of the ship as it does.
- Completing a card's word (or clicking it) fires a Shot from the ship to the middle of that card, for the Shot duration, in the Streak's Shot colour, as a Kill's Shot flies; this goes for a buy, a Hangar switch, `back` and `next`, and for nothing that does nothing. The word's effect (the buy, the switch, the Stage or screen it opens) happens as the Shot leaves, so the Shot flies over the card's new state (and over the Stage or screen that `next` or `back` opens).
- The start page's `Words: N` line and the HUD's "Esc: menu" hint go.
- Words per minute leaves out Breaks and the time the window was away, and includes Bomb Challenges.
- Nothing else introduces a mechanic: no tutorial, legend or first-time hint beyond section 5's capitals line.

## 17. Settings

### Builds ([ADR 0007](../../docs/adr/0007-settings-are-a-playtesting-tool.md))

- A build flag, in a second local build target, compiles the Settings page in with compiler pragmas. The native build cannot stand in for it.
- The deployed build uses the defaults in code, ignores stored settings and has no Settings word or button. The local build has its own browser storage, for settings and progress.

### Behaviour

- All defaults live in one data file in the repo, built into the game. "Copy defaults file" copies the whole file with the current values. Only values differing from defaults are stored.
- The page starts with a diff summary: each changed value as "name: default → current" with its own reset, or "All defaults".
- On the game page a button opens the same page as a panel that pauses the Round, the field staying visible; after closing, a key or click resumes. Keys typed into its fields never reach the game.
- A new value applies the next time the game reads it; nothing already created is rebuilt. Enemy speed, colours and view at once; pace, counts and Word length from the next spawn; Mini-bosses, Bosses, Shots and Plus Signs already out keep theirs; prices and strengths at the next purchase or use; Starting Lives and Starting Stage next Round. A shorter time between spawns never releases a burst.
- Today's settings migrations are removed and settings saved today are discarded. A changed default needs no migration.

### The list

Every balance number is a setting. The build writes each range (wide, only stopping values that would break the game) and one-sentence description (ADR 0005), and lists them in its ticket for the owner to review.

| Group | Settings and defaults |
|---|---|
| Stages (one table, 18 rows) | pace, length, Word letters, Mini-bosses, Boss Words, Enemy speed, extra letters (section 4) |
| Rules | Starting Lives 3; Grace Period 2 s; Streak group size 10 |
| Spawning | breather 4 s; Wave pace from 92% to 108%; Power Enemies 2, Bolt Enemies 4, Comets 2 per Stage; Extra Enemy letters 3 to 12; Hit distances 1.1, 1.6, 2.4 |
| Mini-bosses and Bosses | Mini-boss Words 2; longer-Word chance 70%; at most 3 letters longer; approach time 1.3; Hit pushback 50% of the way to the edge |
| Upgrades | per rank +1 Life, +0.25 s, 4%, 20%; maximum Hangar ranks 2, 3, 3, 3; Trader Outpost 3, 5, 5, 5 |
| Charge | Level size 0.3 × pace; drains 0.4, 0.65, 0.9, 1.15; Sticky Fill hold 1 s, slide 0.6 Levels/s |
| Powers | reaches 4, 7, 10, 12.5; freeze 4 s; push back 6; double Points 4, 7, 9, 12 s |
| Comets | speed 2×; symbols 3 to 5; reaches 3, 4.5, 6, 7.5; push 4 (+2); freeze 3 s (+1); Jackpot 4 s (+2); 3 ranks |
| Bombs | held 2; challenge Words 10, of 3 to 8 letters; radius 5 to 26.5; speed 50% to 150% |
| Prices | Upgrade rank 20 (+10); restore 20 (+10); Bomb 25 (+15); Comet kind 30; Comet rank 20 (+10); Hangar ranks 25, 60, 150; Comet unlock 40 |
| Camera | view height **35** (was 26); time constant 0.6; inset 0.1; Player margin 3; follow 0.1 |
| Animation | Shot duration **0.3** (was 0.12); Plus Sign and Cursor settings as today |
| Timing | longest tick as today |
| Colours | today's, with Stage 1 to 6 for Tier 3 to 8 and the star colour for the dot grid; Word plate opacity as today |
| Testing shortcuts | Starting Stage 1; saved Bolts. Starting Stage is not in the defaults file |

**Removed:** Enemies per Tier, First Tier, Last Tier, both spawn intervals, Extra spawn distance, Enemy speed as a single value.

**Fixed, not settings:** 18 Stages, 4 Charge Levels, 3 shown Words, 3 Waves, the new animation times, the 1 s before a Break or winning screen, the 2 s capitals line, doubling by the double Points Power and Jackpot, one Life per restore.

## 18. Saved progress

| Saved | When written |
|---|---|
| Streak, Bonus | as today |
| Bolts | the moment earned, and on a purchase |
| Hangar ranks and switches, Comet unlocks | on change |
| Furthest Stage | the moment a Stage is reached |
| Whether a Round was ever won (yes or no) | at the winning Kill |

- "Reset progress" (start page, every build, two clicks) clears all of it and leaves settings alone.
- Today's save is migrated: Streak and Bonus kept, Total Points discarded, Bolts 0.
- Ranks above a lowered maximum are cut, with no refund.
- A save from a newer version is left untouched, and that page cannot save progress. The menu shows one line saying so; Reset progress still overwrites it. The saved Bolts shortcut writes the save once and is never read back. The Starting Stage shortcut never raises the Furthest Stage. With no WebGL the page shows a plain message that the game needs WebGL.
- Once won, the win shows in place of the Furthest Stage number. Before the first Round neither shows.

## 19. Order of implementation

The game is playable after each step. Each step adds its own HUD parts, settings, tests and README text. Where a step needs something a later one brings, it keeps today's behaviour or the simplest stand-in named here.

| Step | Brings | Until a later step | Owner checks |
|---|---|---|---|
| 1. Groundwork | Renames; word list to 14; defaults file, local build, settings page changes and live panel; saved progress migration, Total Points removed | Six Stages behave as today's Tiers; Points have no use until step 6. Measure the first Round's start-up time with the longer list (see [first Enemy delay](../first-enemy-delay/issues/01-first-enemy-delay.md)) | Setting ranges and sentences |
| 2. Pixel field | Bitmap font, ship images, stars, 35-unit view, blended edges, the HUD's own pixel | HUD layout and web page menus as today | **Early:** text reads well (fallback: whole screen pixels, view varying by window) and Words are not too small (else lower the view height) |
| 3. Stages | The 18-Stage table, Waves, pace, Extra Enemies, Stage speeds and colours, winning, Furthest Stage, Stage progress | A Stage ends when its Waves are over and the field is empty; winning is clearing Stage 18 and shows in the Round Summary | |
| 4. Mini-bosses and Bosses | Lists, hulls, capitals, case matching, both red lines, Breaks | The Break is an empty field ended by Enter | |
| 5. Screens | Typed menus and clicks on the canvas: start page, Break, winning screen, Round Summary, paused notice | The Break offers only `next`; no `hangar` word | |
| 6. Trader Outpost | Upgrades, `repair`, Points multipliers and fractions | No Bombs or Comet cards | The card layout |
| 7. Bolts and Hangar | Bolt Enemies, Bolts, the Hangar's Upgrades and switches | No Comet unlocks | |
| 8. Charge and Power Enemies | The Charge, Powers, reach circles, timers | | |
| 9. Bombs | Buying, the challenge, the blast | | |
| 10. Comets | Symbols, the three kinds, unlocks and ranks, Jackpot | | |

## 20. Tests and checks

- Pure rules are tested in `common/test`, the renderer's pure layer in `renderer/test`, test first where practical. A seed keeps giving a fixed game.
- Each step's rules get tests from the numbers here; tests of removed rules (Tiers, spawn intervals, migrations) are replaced.
- `tools/check-words.sh` covers lengths up to 14.
- Browser behaviour is checked in headless Chrome against the built page, as now.
- The gates in the README apply: no warnings in the app's modules.

## Out of scope

- Setting how much Upgrades help in all.
- Audio; touch and mobile input; accounts, server logic and leaderboards.
- Goals, challenges and records beyond the Furthest Stage.
- Enemy movement variety beyond Comets.
- Weak-key training.
- A choosable starting Stage for players, and continuing after a win.
- The open point of ADR 0001 (the Camera passing the slide window).
