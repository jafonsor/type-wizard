Type: grilling
Status: resolved
Blocked by:

# Balancing numbers

## Question

What are the starting numbers of the new mechanics, taken together?

- The pace curve, warm-up, Stage length, Wave count and breathers, and whether a winning Round still lasts about 8 minutes with Mini-boss and Boss Words.
- Frequencies and list lengths: Mini-bosses, Boss lists, Power Enemies, Bolt Enemies, Comets.
- Strengths and ceilings: each Upgrade's ranks (Hangar and Trader Outpost), Charge Levels and drain, each Power, each Comet kind and its ranks, the Bomb's minimum range and speed shares.
- Prices: Upgrades, restoring a Life, Comets, Bombs and their rise, Comet unlocks and Hangar ranks.
- What "winning with every Upgrade still needs typing close to the Comfortable Pace" means in numbers.

## Answer

Agreed with the owner, 2026-11-30. All numbers are starting values: they rest on the rough [models](../prototypes/18-balancing/), which leave out Typos, Waves, Powers, Comets, Bombs and Upgrades, so play has to confirm them.

### Stages

A Round is 18 Stages, always from Stage 1, with no warm-up. Killing the Stage 18 Boss wins and ends it. The Furthest Stage is shown on the start page and the Round Summary.

| Stage | Pace (wpm) | Length (s) | Word letters | Mini-bosses | Boss Words | Enemy speed (units/s) | Extra letters |
|---|---|---|---|---|---|---|---|
| 1 | 20 | 35 | 3 | 2 | 5 | 1.000 | |
| 2 | 27 | 40 | 4 | 3 | 6 | 1.025 | |
| 3 | 34 | 45 | 5 | 3 | 7 | 1.050 | |
| 4 | 41 | 50 | 6 | 4 | 8 | 1.075 | |
| 5 | 48 | 55 | 7 | 4 | 9 | 1.100 | |
| 6 | 55 | 55 | 8 | 4 | 10 | 1.125 | |
| 7 | 62 | 55 | 9 | 5 | 11 | 1.150 | |
| 8 | 70 | 55 | 10 | 5 | 12 | 1.175 | |
| 9 | 78 | 55 | 11 | 5 | 13 | 1.200 | |
| 10 | 86 | 55 | 12 | 5 | 14 | 1.225 | |
| 11 | 95 | 55 | 12 | 5 | 15 | 1.250 | 4% |
| 12 | 105 | 55 | 12 | 6 | 15 | 1.275 | 8% |
| 13 | 116 | 55 | 12 | 7 | 15 | 1.300 | 12% |
| 14 | 128 | 55 | 12 | 7 | 15 | 1.325 | 16% |
| 15 | 142 | 55 | 12 | 8 | 15 | 1.350 | 20% |
| 16 | 158 | 55 | 12 | 9 | 15 | 1.375 | 24% |
| 17 | 178 | 55 | 12 | 10 | 15 | 1.400 | 28% |
| 18 | 200 | 55 | 12 | 11 | 15 | 1.400 | 32% |

- **Pace:** every letter of every Enemy counts towards it, so the wait after a spawn follows that Enemy's letters. It climbs from 92% to 108% of the Stage's figure over 3 Waves with two 4 s breathers, faster inside the Waves so the Stage averages its figure.
- **Mini-bosses** carry about a third of the Stage's letters. About 70% of Mini-boss and Boss Words are 1 to 3 letters longer than the Stage's length, up to 14.
- **Extra Enemies** (Stages 11 to 18) are ordinary Enemies with one lowercase Word of a random 3 to 12 letters, on top of the pace (the last column). Never Power or Bolt Enemies.
- **Approach:** a Mini-boss or Boss leaves 30% more time than typing its list at the Stage's pace takes, and is never faster than other Enemies. It Hits at 1.6 units (Mini-boss) or 2.4 (Boss) between centres.
- **Per Stage:** 2 Power Enemies, 4 Bolt Enemies and, once bought, about 2 Comets.

### Strengths

| Mechanic | Values |
|---|---|
| Charge | A Level holds 0.3 x the Stage's wpm in letters; drains at 40, 65, 90 and 115% of the Stage's pace from the lowest Level up; stays equally full across a Stage change |
| Powers | Reach 4, 7, 10, 12.5 units by Charge Level; freeze 4 s; push back 6 units; double Points 4, 7, 9, 12 s; restore one Life |
| Comets | Reach 3, 4.5, 6, 7.5 units; twice the Stage's Enemy speed; 3 ranks each: Shockwave push 4 units (+2), freeze 3 s (+1), Jackpot 4 s (+2) |
| Bomb | Radius 5 units at 50% of the Stage's pace or below (and after a Typo), linear to 26.5 at 150% |

| Upgrade | Each rank | Hangar ranks | Trader Outpost ranks |
|---|---|---|---|
| Maximum Life (3 to start) | +1 | 2 | 3 |
| Grace Period (2 s to start) | +0.25 s | 3 | 5 |
| Slower Enemy movement | 4% | 3 | 5 |
| More Points | +20% | 3 | 5 |

Upgrades are there to help; how much in total is not set on this map.

### Prices

Set for a player at 40 wpm with a Typo every 20 Words and no starting Streak (typically ends in Stage 5 with about 190 Points and 30 Bolts).

| Trader Outpost item | Points | Each next one |
|---|---|---|
| Upgrade rank (each Upgrade separately) | 20 | +10 |
| Restore a Life | 20 | +10 |
| Bomb | 25 | +15 |
| Comet kind (once per Round) | 30 | |
| Comet rank (each kind separately) | 20 | +10 |

| Hangar item | Bolts |
|---|---|
| Upgrade ranks 1, 2, 3 | 25, 60, 150 |
| Comet unlock | 40 each |

The whole Hangar is 910 Bolts, about 30 Rounds, probably fewer as players get further.

### What the models showed

- The earlier numbers did not fit together: with 75 s Stages and a pace ending at 130% of the Comfortable Pace, a winning Round passed 10 minutes and a player at that pace could not win.
- With the ladder, a 40 wpm player typically ends in Stage 5 after about 5½ minutes, 60 wpm in Stage 8 after about 9, 100 wpm in Stage 13 after about 15. Beating Stage 18 takes about 220 to 240 wpm and about 20 minutes.

### Rules this changes

- Each Stage has a fixed pace (ADR 0006); the Comfortable Pace, its default and the suggestion after a Round are gone.
- Winning ends the Round; there is no continued play.
- There are 18 Stages, Words run to 14 letters and Mini-bosses per Stage vary.
- Some ordinary Enemies have Words of other than the Stage's length.
- A Round has no set target length.
- The Furthest Stage is kept between Rounds.

### Replaces from earlier tickets

- "Shape of a Round": the Comfortable Pace, the pace curve and warm-up, continuing, and the Round length.
- "What upgrades may do": winning with no Upgrades at a set pace, and with every Upgrade maxed needing typing close to it.
- "Bosses and Mini-bosses": 5 Mini-bosses, Boss lists of 5 to 10, the 10-letter limit, continued Boss cycles and the 8 minute aim.
- "Rewarding a steady pace" and "Bombs": shares of the Comfortable Pace are shares of the Stage's pace; a Charge Level is no longer 12 letters.
- "Starting Tier and the old Tier settings": 6 Stages, the Stage length, opening pace and final pace values, and the warm-up.
- The map's scope: one personal record, the Furthest Stage, is now in.

Not checked: whether the word list has enough Words of 9 to 14 letters for the start-letter rules.

Glossary updated: Stage, Round, Word, Boss, Available Letter, Round Summary, Phase; new: Extra Enemy, Furthest Stage; removed: Comfortable Pace.

## Comments

- Each resolved ticket on the map states its own starting values; collect them first. Points depend heavily on the Bonus, which has no cap (see "Points and the store").
- 2026-11-30. From "How Mini-bosses and Bosses look": the hull sizes are settled (Mini-boss 2.3 x 1.6 units, Boss 3.9 x 3.4). How close each new shape must come to make a Hit was not judged (today it is half the Player's side plus half the Enemy's), and the approach time of a Mini-boss or Boss depends on it.
- 2026-11-30. A throwaway model (nearest Enemy first, constant speed; no Typos, Powers, Comets, Bombs or Upgrades) showed the earlier numbers do not fit together: with 75 s Stages and a curve ending at 130% a winning Round passes 10 minutes and a player at the Comfortable Pace cannot win.
- 2026-11-30, agreed with the owner: each Stage has its own fixed pace, replacing the Comfortable Pace (so the pace suggestion goes, and the Charge drain and Bomb range follow the Stage's pace); a Round is beaten by reaching the end; Stages are added until the pace needed is absurd; early Stages are shorter (35 s, growing); every Round starts at Stage 1; faster Enemies means mainly arriving more often, with movement speed rising only a little. The owner proposed this in place of scaling the game to the Comfortable Pace.
- 2026-11-30, agreed with the owner: 18 Stages paced at 20, 27, 34, 41, 48, 55, 62, 70, 78, 86, 95, 105, 116, 128, 142, 158, 178 and 200 wpm, every letter counting towards the pace; Stage length 35 s growing by 5 s to 55 s, replacing the 5 to 10 minute Round; Words 3 letters at Stage 1, one more per Stage to 12 at Stage 10, Mini-boss and Boss Words 1 to 3 longer (about 70% of them) up to 14; Boss list 4 plus the Stage number, up to 15; Enemy speed 1.0 rising by 0.025 per Stage to 1.4; killing the Stage 18 Boss wins and ends the Round, with no continued play; the Furthest Stage is shown on the start page and Round Summary; Mini-boss Hits at 1.6 units and Boss Hits at 2.4.
- 2026-11-30. Also agreed was Mini-bosses per Stage as pace divided by 8, but it gives them about 73% of the letters from Stage 10, leaving about 10 ordinary Enemies in Stage 11. Put back to the owner.
- 2026-11-30, from the owner: after Stage 10, add extra Enemies with a random number of letters.
- 2026-11-30, agreed with the owner: from Stage 11, extra ordinary Enemies with one lowercase Word of a random length (3 to 12 letters) come on top of the Stage's pace, adding 4% more letters at Stage 11 and 4% more each Stage to 32% at Stage 18; they are never Power Enemies or Bolt Enemies. Mini-bosses carry about a third of each Stage's letters (2 in Stage 1, 4 in Stage 5, 5 in Stages 10 and 11, 8 in Stage 15, 11 in Stage 18), replacing pace divided by 8.
- 2026-11-30, from the owner: Upgrades are there to help, but this map does not quantify how much. The earlier rule that winning with every Upgrade still needs typing close to a set pace is not turned into a number.
- 2026-11-30, agreed with the owner: pace climbs from 92% to 108% of the Stage's wpm, over 3 Waves with two 4 s breathers, faster inside Waves so the Stage averages its pace; a Mini-boss or Boss leaves 30% more time than typing its list at the Stage's pace takes and is never faster than other Enemies; a Charge Level holds 0.3 x the Stage's wpm in letters, draining at 40, 65, 90 and 115% of the Stage's pace, the bar staying equally full across a Stage change; Powers reach 4, 7, 10 and 12.5 units by Charge Level (freeze 4 s, push back 6 units, double Points 4, 7, 9 and 12 s, restore one Life); Comets reach 3, 4.5, 6 and 7.5 units, at twice the Stage's Enemy speed, with Shockwave push 4 units +2 per rank, freeze 3 s +1, Jackpot 4 s +2, 3 ranks each; Bomb radius 5 units at 50% of the Stage's pace or below (and after a Typo), linear to 26.5 at 150%; every Stage keeps 2 Power Enemies, 4 Bolt Enemies and about 2 Comets.
- 2026-11-30, agreed with the owner: prices are set for a player at 40 wpm with a Typo every 20 Words and no starting Streak. Upgrade ranks: +1 maximum Life (2 Hangar, 3 Trader Outpost), +0.25 s Grace Period (3, 5), 4% slower Enemy movement (3, 5), +20% Points (3, 5). Trader Outpost, in Points: Upgrade rank 20 then +10 (each Upgrade separately), restore a Life 20 then +10, Bomb 25 then +15, Comet kind 30, Comet rank 20 then +10 (each kind separately). Hangar, in Bolts: Upgrade ranks 25, 60 and 150, Comet unlock 40. The 30 s warm-up is dropped. Waiting for the owner to confirm the whole summary.
- 2026-11-30. The owner confirmed the whole summary.
