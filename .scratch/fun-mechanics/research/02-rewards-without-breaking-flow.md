# Rewards without breaking flow

Research for [ticket 02](../issues/02-research-rewards-without-breaking-flow.md). All sources retrieved 2026-11-28.

How to read the citations:

- **[code]** the game's own shipped source. **[dev]** the developer's own manual, store text, announcement, wiki or talk. **[paper]** the authors' paper or thesis. **[wiki]** a wiki maintained for the game. **[2nd]** a press piece, review or Wikipedia, used only where nothing better was reached.
- "Not verified" means I found no source I could check. "My inference" marks reasoning that no source states.

## Short answers

1. **Typing games.** Power-ups are held and fired by a non-letter key (ZType's EMP on Enter, The Typing of the Dead's items on F1 to F4, The Textorcist's action trinkets on Space), act as soon as they are got, are picked up by typing (Glyphica), or come from XP, loot and permanent purchases. Glyphica, the nearest to Type Wizard, opens its upgrade choice only when the player presses a key, a change its developer made "so as not to disrupt typing flow"; that the menu pauses and is typed is my inference. Multi-word bosses take several forms: long phrases or quiz answers, a passage, several heads or two linked bodies, segments killed in order. ZType has no multi-word enemy in the code I read: its big ships carry one long Word and keep firing short ones.
2. **Survivor-likes.** Vampire Survivors pauses at once on each XP level-up and offers 3 options (sometimes 4). Brotato banks level-ups and resolves them at the end of a timed wave (20 to 90 s), with 4 options, then opens a shop. In Vampire Survivors a gold-funded permanent store sells stats and also rerolls, skips and banishes for the in-Round choice. The Brotato wiki's progression page lists only unlocks, no bought stats.
3. **Flow.** Primary sources agree that unwanted interruptions cost something and that timing matters. Lab studies (office tasks, not games) found that interruptions at task breakpoints cause less frustration, that longer and more demanding interruptions take longer to recover from, and that a few seconds' warning speeds recovery. Jenova Chen's thesis reports that frequent explicit choices broke flow in a prototype and argues for choices made through play. I found no study comparing upgrade pauses with their alternatives in a game, and none about typing games.

## 1. Typing games

### Overview

| Game | How a power-up is obtained | How it is triggered | Pauses for choosing | Bosses / big enemies |
|---|---|---|---|---|
| ZType | 3 EMPs at game start | Enter, any time | None | Big ships with one long word that fire short-word projectiles |
| The Typing of the Dead (Dreamcast) | Barrels, rescued civilians, mid-stage missions | Instant in Arcade; stocked and fired with F1 to F4 in Original | No choice screen described | Boss ends every chapter, with a life gauge |
| Glyphica | XP level-ups, loot chests, pickups, bought augments | Level-up on a key press; choice typed (inferred); pickups activated | Yes, when the player asks (inferred) | Boss ends each trial; several multi-part designs |
| Epistory | XP spent on upgrades; elements unlocked in dungeons | Typing (element switched by typing its name) | Not verified | Swarm "nests"; bosses not verified |
| Nanotale | Level-up perks; spells unlocked | Spell, modifier and target typed | Not verified | At least one boss battle (Great Serpent) |
| The Textorcist | Trinkets dropped by bosses | Equipped in the hub; action trinkets fired with Space | None described | The game is built around boss fights |

### ZType

From the shipped script [`zty.pe/ztype.min.js`](https://zty.pe/ztype.min.js) [code] (build `v=1793183317`):

- A game starts with `emps=3`. Enter calls `spawnEMP`, which spends one. I found no code that adds more.
- The EMP is a ring that grows from the ship for one second, to about 260 game pixels by my reading of the formula, and destroys every enemy it reaches, projectiles included. It adds no score or kill count and leaves the letter streak alone.
- The only other reward is a score multiplier on the correct-letter streak: ×2 at 20, ×3 at 50, reset by a wrong letter (`MULTIPLIER_TIERS`).
- Waves: when a wave's spawn list is empty and only the player is left, "WAVE n CLEAR" shows for about 2 s and the next wave starts by itself. On desktop each wave shortens the spawn wait (×0.97, floor 0.2 s) and raises speed (×1.05).
- Big enemies each have **one** word. Mines: 3 to 6 letters. Destroyers (added every 3rd wave): 7 to 10 letters, firing a homing missile with its own 2 to 5 letter word every 5 s. Oppressors (every 7th wave): 9 to 12 letters, firing 8 one-letter bullets every 7 s. My inference: a big enemy's pressure is that it forces the player to leave the long word and clear projectiles. Backspace drops the current target.
- Opening the menu (Esc) stops the game update. No other pause exists in the wave flow.

The author's 2011 write-up states the design rule "favour the player" and that targeting a shared first letter takes the closer enemy ([Mozilla Labs guest post](https://blog.mozilla.org/labs/2011/02/z-type/) [dev]). It does not discuss power-ups or bosses.

### The Typing of the Dead (Dreamcast, 2000)

From the [US Dreamcast manual, scanned at the Internet Archive](https://archive.org/download/SEGADreamcastManuals_201812/Typing%20of%20the%20Dead%2C%20The%20%28USA%29_text.pdf) [dev] (page numbers are the manual's):

- **Stage shape** (p. 6-7): typing, sometimes a "mission" given halfway through a stage (for example a kill count within a time limit) that awards an item, then a boss, then a results screen and chapter select. So the natural stop is after the boss.
- **Bosses** (p. 7): one at the end of every stage; "Every boss has a characteristic attack (the way that the words are displayed)"; it is defeated when its life gauge is empty. [Wikipedia](https://en.wikipedia.org/wiki/The_Typing_of_the_Dead) [2nd] adds that boss fights use long phrases or questions and that phrases grow longer and more complex through the game.
- **Items** (p. 15, 22): obtained by breaking barrels and the like. In Arcade Mode they act immediately. In the Dreamcast-only Original Mode some are stocked in an item box and used "whenever you choose" with F1 to F4.
- **Item effects** (p. 22): weaken zombies (tranquilizers); also negative ones (strengthen zombies, scrambled spelling) and a word-genre change. Original Mode adds: any key counts for a fixed time, kill one zombie, protection from damage for a fixed time, kill every zombie on screen.
- **Earned by accuracy** (p. 9-10): each kill fills a bonus gauge that grants an extra life when full; kills without a mistake build "Perfect Points", which fill it faster, and one mistake resets them. Lives also come from rescues and recovery items.
- A Pause key exists, and Esc drops the current target (p. 4-5). The manual describes no upgrade-choice screen.

### Glyphica: Typing Survival (typing survivor-like, early access since 2024)

**Level-ups.** The first patch notes say players "can now level up when you like by pressing the spacebar", that it "helps the game flow better and make you feel like you are in control", and that this is "so as not to disrupt typing flow" ([2024-04-26 update](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5759616966668698728) [dev]). Pending level-ups accumulate and the prompt shows a count ([2024-07 build](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5969041959960646359) [dev]).

- The key had to move when spaces and punctuation became typable: to Ctrl ([Update 0.5](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6212244583179889682)), then Space again if that option is off ([fix](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6212244583182594239)) and Enter if it is on ([fix](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6212244583190708951)) [dev].
- The choice is typed and the game is paused for it. This is my inference from a fixed bug, "typing the wrong word in upgrade/loot menu sometimes unpauses the game" ([2024-04-26](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5759616966668698728)).
- Rerolls are limited; runs were changed to start with 3 ([Update 2](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1784506358977379) [dev]). At least one level-up option is always an upgrade ([Update 6](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1806698490680734) [dev]). The number of options: **not verified**.

**Keeping the typing intact.** If an enemy dies while its word is being typed, the word stays until completed or mistyped. The same update added a pause menu that hides words "to prevent abuse" ([2024-04-26](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5759616966668698728) [dev]).

**Other rewards** ([developer wiki](https://alias.black/glyphica/wiki_english.html) [dev]):

- Level-up weapons (at most 4) mostly fire off the player's typing, for example completing words that start with certain letters.
- A treasure-chest pickup shows random loot; choosing one gives a passive for the rest of the run. Trial bosses drop a chest of rare loot only.
- Field pickups (Shield, Health, Re-roll, Double Damage, Freeze) are activated by the player; patch notes show they carry words ([2024-05 fix](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5766372999950198382) [dev]).
- Permanent: augments bought with coins and equipped before a run ([Update 1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6148070194801597518)), plus permanent weapon upgrades ([Update 12](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1840944183779543)) [dev]. One augment turns a mistype into the loss of a drone instead.
- "Typist" mode removes weapons, upgrades and experience: "just typing" ([Update 1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6148070194801597518) [dev]).

**Bosses and big enemies.**

- A boss guards the end of each trial ([store page](https://store.steampowered.com/app/2400160/) [dev]).
- Poet is fought through a text passage ([Update 2 fixes](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1784506358977379)); Cypher scrambles the letters of words ([Update 5 changelog](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1800991756273113)) [dev].
- Cerberus has three heads that keep shooting enemies, designed to give fast typists "a lot of words to type in rapid succession" ([Update 4](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1795283637946812) [dev]).
- Gemini is two bodies that heal each other to the higher health, forcing the player to split attention ([Update 6](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1806698490680734) [dev]).
- Mini-boss-like enemies: the Wurm's segments must be destroyed in sequence; the Splitter breaks into separate enemies; the Warder, an elite, makes nearby enemies invulnerable until it dies ([wiki](https://alias.black/glyphica/wiki_english.html) [dev]).
- The developer later eased boss difficulty after complaints ([Update 7](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1814309641405829) [dev]).

### Epistory, Nanotale, The Textorcist

- **Epistory** has adaptive difficulty and is played wholly by keyboard ([store page](https://store.steampowered.com/app/398850/) [dev]). Puzzles and kills give XP that buys upgrades (for example a faster mount, fast travel); elements are switched by typing their names; "nests" are swarms from all directions ([GameRamble review](https://gameramble.com/?p=15099) [2nd]). Upgrading also asks for typed input ([Geeks of Doom interview piece](https://geeksofdoom.com/2016/02/17/pax-south-2016-interview-thibaut-hanson-epistory-fishing-cactus) [2nd]). Bosses and pause behaviour: **not verified**.
- **Nanotale**: spells are combined and enhanced ([store page](https://store.steampowered.com/app/944920/) [dev]) by typing the spell and modifiers, then the target ([KeenGamer](https://www.keengamer.com/articles/reviews/pc-reviews/nanotale-typing-chronicles-review-a-key-tapping-good-time/) [2nd]). Level-ups offer a choice of perks ([Noisy Pixel](https://noisypixel.net/nanotale-review-pc/) [2nd]). A Great Serpent boss battle was added in 2020 ([announcement](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/3309530667990458974) [dev]). Its mechanics, and whether choices pause: **not verified**.
- **The Textorcist** mixes typing with bullet dodging across boss fights, each with its own typing twist ([store page](https://store.steampowered.com/app/940680/) [dev]). Bosses drop trinkets in three tiers: beat it; beat it losing no hearts; beat it with no typing errors. A trinket either helps and lowers the score or hinders and raises it. Up to 5 slots open with story progress, trinkets are equipped at a wardrobe in the hub, and one "action" trinket at a time is activated with Space ([Forgotten Relics update](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/2412159905925915577) [dev]).

## 2. Survivor-likes

### Vampire Survivors

**In-run choice** ([wiki: Level up](https://vampire.survivors.wiki/w/Level_up) [wiki]):

- Trigger: collecting enough experience gems. The first level-up needs 5 XP and the cost rises by 10 per level up to level 20, then 13, then 16.
- The game pauses at once, resumes after the pick, and the character is briefly invulnerable.
- 3 options, with a Luck-based chance of a 4th. Options are new weapons or passives, or upgrades of owned ones. Reroll, Skip and Banish exist if unlocked. A "Random LevelUp" toggle picks for the player.
- How often it happens per minute: **not verified** (it depends on play).

The developer has said two options were too few, more than three to four felt overwhelming, and "three to four" was the balance ([Android Police interview](https://www.androidpolice.com/vampire-survivors-developer-interview/) [dev, via press]).

**Rewards without a choice:**

- Bosses drop chests that mostly grant 1, 3 or 5 random upgrades ([wiki: Treasure Chest](https://vampire.survivors.wiki/w/Treasure_Chest) [wiki]). That page does not say whether the game pauses.
- Pickups dropped by light sources act as momentary power-ups: Rosary kills all non-immune enemies, Orologion freezes enemies for 10 s, Nduja gives fire breath for 10 s, Vacuum pulls in all gems ([wiki: Pickups](https://vampire.survivors.wiki/w/Pickups) [wiki]).

**Boss rhythm.** On the first stage, a 30-minute run, scheduled bosses arrive at minute 1 and then every one or two minutes, many carrying a chest; swarms and walls are scheduled between them ([wiki: Mad Forest](https://vampire.survivors.wiki/w/Mad_Forest) [wiki]). My inference: these are tougher single enemies inside the normal flow, not separate fights.

**Between runs** ([wiki: PowerUps](https://vampire.survivors.wiki/w/PowerUps) [wiki]; [store page](https://store.steampowered.com/app/1794680/) [dev]):

- Gold gathered in a run buys permanent stat ranks for all characters. Each costs more with its own rank and with the total ranks owned. Full refund at any time.
- The store also sells Reroll, Skip and Banish (2 uses per rank), so the permanent economy buys control over the in-run choice. Others raise XP gain, luck, gold gain, or add a revival or an extra projectile; Curse makes the run harder.

### Brotato

- **Waves**: 20, starting at 20 s and growing by 5 s up to 60 s, the last 90 s. Elite and horde waves appear at higher difficulty and are announced in the shop; wave 20 is the boss wave ([wiki: Waves](https://brotato.wiki.spellsandguns.com/Waves) [wiki]). So a stop comes after every 20 to 60 s of play, about 17.5 minutes of combat in all (my sum).
- **Level-ups**: XP needed is (level + 3)². Each level gives +1 max HP and an upgrade chosen **at the end of the wave** ([wiki: Experience](https://brotato.wiki.spellsandguns.com/Experience) [wiki]). 4 options in 4 quality tiers, rerollable for materials, with guaranteed higher tiers at levels 5, 10, 15, 20 and every 5th from 25 ([wiki: Upgrades](https://brotato.wiki.spellsandguns.com/Upgrades) [wiki]).
- **Between waves**: crates are kept or recycled, banked upgrades chosen, then a shop of up to 4 items, with paid rerolls and free locking ([Waves](https://brotato.wiki.spellsandguns.com/Waves), [Shop](https://brotato.wiki.spellsandguns.com/Shop) [wiki]). Elites and wave-20 bosses drop legendary crates ([Consumables](https://brotato.wiki.spellsandguns.com/Consumables) [wiki]).
- **Between runs**: winning and challenges unlock characters, items, weapons and difficulty levels ([wiki: Progress](https://brotato.wiki.spellsandguns.com/Progress) [wiki]). I found no bought permanent stats; no source states outright that there are none. The [store page](https://store.steampowered.com/app/1942280/) [dev] confirms the shop between waves.
- Blobfish's reason for deferring choices to wave end: **not verified** (no developer statement found).

### In-run and permanent, side by side

| | Trigger of choice | Options | When it interrupts | Permanent layer |
|---|---|---|---|---|
| Vampire Survivors | XP level | 3, sometimes 4 | Immediately | Bought stats and choice controls (gold) |
| Brotato | XP level, then shop | 4 upgrades; up to 4 shop items | End of wave | Unlocks only (see above) |
| Glyphica | XP level; chests | Not verified | When the player presses the key | Bought augments and weapon upgrades (coins) |

## 3. Interrupting a player, and alternatives to a full pause

### Flow and game design

- **Chen, [*Flow in Games*](https://www.jenovachen.com/flowingames/Flow_in_games_final.pdf)** (MFA thesis) [paper]. Choices give a sense of control, but frequent ones "might become potential interruptions". In his prototype *Traffic Light*, which asked between rounds whether to go faster or slower, the choices lengthened play (1-2 min to about 5-12 min) yet "the frequent DDA choices broke the player's Flow ... eventually reduces the player's control". His remedy is to "embed choices into the gameplay": in *flOw*, what the player eats sets the difficulty. Limits: small prototypes, no study design or sample sizes reported, and the choices studied are about difficulty, not upgrades.
- **Sweetser and Wyeth, GameFlow** (ACM Computers in Entertainment 3(3), 2005) [paper]. Concentration criteria include that players "shouldn't be burdened with tasks that don't feel important" and "should not be distracted from tasks that they want or need to concentrate on"; control criteria ask for a sense of control over starting and stopping. I read a [course handout reproducing the criteria](https://fabrique-formations.univ-lille.fr/fileadmin/user_upload/learning-fab/Documents/Echelles_REFA/Autotelisme-flow/GameFlow_Sweeter_2005.pdf), not the journal article. It is an evaluation model, not an experiment.
- **Booth, [*The AI Systems of Left 4 Dead*](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)** (Valve, 2009) [dev]. "Constant, unchanging combat is fatiguing"; "long periods of inactivity are boring". The Director builds up, holds the peak 3-5 s, then relaxes for 30-45 s (or until the team has advanced), and waits for "a natural break in the action" before starting the relax period. Boss events are not suppressed by this pacing because they are meant to change it. This is about breathers inside continuous play, with no menu.

### Interruption research (not games)

All are desktop or lab tasks; applying them to a typing game is my inference.

| Study | Finding | Limit |
|---|---|---|
| [Adamczyk and Bailey, CHI 2004](https://hci.rwth-aachen.de/materials/conferences/CHI2004/1p271.pdf) | Interrupting at predicted task breakpoints gave less annoyance (56% lower than the worst moments, by their figures), frustration and time pressure | 16 people; no significant effect on resumption lag |
| [Iqbal and Bailey, CHI 2008](https://interruptions.net/literature/Iqbal-CHI08.pdf) | Holding notifications until a breakpoint reduced frustration and reaction time; the average wait was under 90 s | No effect on resumption time shown |
| [Monk, Trafton and Boehm-Davis, J. Exp. Psych. Applied 2008](https://www.interruptions.net/literature/Monk-JEPA08.pdf) | Longer and more demanding interruptions led to longer resumption times (durations up to 1 min) | Interleaved lab tasks |
| [Trafton et al., Int. J. Human-Computer Studies 2003](https://interruptions.net/literature/Trafton-IJHCS03.pdf) | An 8 s warning before the interruption led to faster resumption; the authors suggest 1-2 s may do, or letting the person control the delay | The gain (about 4 s) shrank as unwarned people adapted; complex task |

### Alternatives to an immediate full pause

| Alternative | Seen in | Support found |
|---|---|---|
| Player decides when the pause happens | Glyphica | Developer's stated flow reason; Trafton's suggestion of user control |
| Bank choices for a breakpoint (wave end, after a boss) | Brotato; The Typing of the Dead's chapter end | Breakpoint studies (less frustration) |
| Warn before stopping | none found in a game | Trafton |
| Choose through play (what you kill or collect) | *flOw*; typed pickups in Glyphica | Chen |
| Hold the power-up, fire it with a non-letter key | ZType (Enter), The Typing of the Dead (F1-F4), The Textorcist (Space) | Design precedent only |
| No choice: instant or random reward | Vampire Survivors chests, pickups, Random LevelUp | Design precedent only |
| No upgrades at all | Glyphica Typist mode | Design precedent only |
| Soften the return | Vampire Survivors' brief invulnerability | Design precedent only |
| Slow motion while choosing | no checked example | **Not verified** |

## Bearing on "Power Enemies" and "Upgrade stop or no stop" (my inference)

- A Power Enemy has precedents for both an effect at the Kill (clear all, freeze) and a held effect fired later. A held one needs a key that no Word uses. If symbols or capital letters become typable, check that key again, as Glyphica had to.
- A choice typed while play continues would compete with the Words for first letters, so it needs a rule alongside Focus, Available Letter and Repeated Letter. I found no game that offers an upgrade choice this way while enemies keep coming.
- Any stop should settle: what happens to the Focused Word and a Lock, whether Words are hidden (reading ahead would be free practice time), and how play resumes (a countdown, a Grace Period-like protection).
- A choice banked until a breather or a Boss Kill has the best support here, and still leaves open how long the wait may be in a 5 to 10 minute Round. Brotato's cadence (a stop every 20 to 60 s) comes from a longer, non-typing game and shows no flow measurement.

## Not verified, in one place

- Glyphica: number of level-up options.
- Epistory and Nanotale: pause behaviour and boss mechanics; Epistory bosses at all.
- The Typing of the Dead: exact boss phrase rules beyond the manual and Wikipedia; its Overkill version's upgrades.
- Vampire Survivors: level-ups per minute; whether chest opening pauses.
- Brotato: why choices wait until wave end; explicit confirmation of no permanent stat store.
- Any study of upgrade pauses, slow-motion choices, or interruptions in typing games.
- Several community wikis and pages (a House of the Dead wiki, StrategyWiki, GameDev.net, a Steam guide) refused automated retrieval and were not used.
