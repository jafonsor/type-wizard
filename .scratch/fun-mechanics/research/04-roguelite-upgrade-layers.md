# Roguelite upgrade layers

Research for [ticket 14](../issues/14-research-roguelite-upgrade-layers.md). All sources retrieved 2026-11-28. It builds on [Rewards without breaking flow](02-research-rewards-without-breaking-flow.md), which covers how choices are triggered and shown; that is not repeated here.

How to read the citations:

- **[dev]** the developer's own announcement, patch notes, FAQ, store text or wiki. Steam announcements were read through Steam's news feed.
- **[wiki]** a wiki maintained for the game, read through a fetch tool that summarises pages, so treat exact numbers as the wiki's report as relayed.
- **[wiki, search]** seen only as a search tool's summary of the page, because the site refused automated retrieval. Weaker.
- **[2nd]** a press piece or Wikipedia.
- "Not verified" means I found no source I could check. "My inference" and "my comparison" mark reasoning or arithmetic that no source states.

"Run" is these games' word for one play. The last section, about Type Wizard, says Round.

## Short answers

1. **Effects.** The permanent layer mostly gives small stat ranks, access to more content, and control over the run's choices (rerolls, rarity odds, starting money or items). The run layer gives the build: weapons, boons, items and temporary consumables. Stats, revivals, healing charges and rerolls often appear in both.
2. **Ceilings.** The layers are limited separately, each in its own way: rank caps per upgrade in the permanent layer, slot counts in the run layer. In Vampire Survivors, for 14 effects found in both, the permanent maximum is below the run item's maximum for 12 and equal for 2 (my comparison). Rising prices slow buying; rank caps and slots do the limiting.
3. **Against trivial runs.** Rank caps, and difficulty the player chooses to raise, which most games checked offer. Several let permanent upgrades be refunded, disabled or reset. Rogue Legacy 2 also had to make later difficulty harder because veterans coasted. I found no bought permanent power in Slay the Spire or Brotato.
4. **Run shops.** Paid from money that mostly exists only for the run, with prices that rise on reroll or repeat purchase, and consumables bounded by slots, refills or duration. I found no checked game that sells screen-clearing bombs for run money at a stop right after a boss.

## 1. Which effects sit in which layer

| Game | Permanent layer | Run layer | In both |
|---|---|---|---|
| Vampire Survivors | Bought stat ranks; rerolls, skips, banishes, seals | Weapons, passive items, Arcanas | Might, armour, cooldown, area, revival and other stats |
| Hades | Mirror of Night talents: combat bonuses, extra life, rarity odds, starting money | Boons, Poms, shop items | Survival charges (a shop item restores one) |
| Rogue Legacy 2 | Manor and Soul Shop upgrades, new classes, higher caps | Relics, limited by Resolve | The permanent layer raises the Resolve budget |
| Dead Cells | Flask charges, kept gold, shop options, gear quality, unlocks | Gear, mutations, shop purchases | Flask charges (a shop sells a refill) |
| 20 Minutes Till Dawn | Runes (small stat ranks and passives) | Upgrade trees, boss tomes | Stats such as damage |
| Brotato | Unlocks only (see 02) | Level-up stats, shop items, weapons | No bought permanent stats found |
| Slay the Spire | Unlocked characters, cards, relics, difficulty | Cards, relics, potions, gold | No bought permanent power found |
| Glyphica (typing) | Augments, weapon upgrades, starting consumables | Level-up upgrades, loot, consumables | Consumables; weapon upgrades |

Sources are given game by game below.

## 2. The ceilings

### Vampire Survivors

Permanent ([wiki: PowerUps](https://vampire.survivors.wiki/w/PowerUps) [wiki]):

- Each PowerUp has its own maximum rank, mostly 1 to 5 (Seals reach 10). Revival and Amount have 1 rank each.
- Price = initial price × (1 + ranks of that PowerUp owned) + a fee of ⌊20 × 1.1^(all ranks owned)⌋, with no fee on the first purchase. The wiki puts the full set at 42,965,380 gold, 39,745,740 of it fees.
- All ranks can be refunded from the same screen. A maxed PowerUp (not rerolls, skips, banishes or seals) can be disabled.

Run:

- 6 weapons and 6 passive items from level-ups; stage pickups can exceed this ([wiki: Level up](https://vampire.survivors.wiki/w/Level_up), [Passive items](https://vampire.survivors.wiki/w/Passive_items), [Weapons](https://vampire.survivors.wiki/w/Weapons) [wiki]).
- Most weapons stop at level 8, most passive items at 5, some at 2.
- 3 Arcanas in a normal run, with special ways past that ([wiki: Arcanas](https://vampire.survivors.wiki/w/Arcanas) [wiki]).
- The run ceiling can be opened: with Limit Break unlocked and switched on, a full build keeps levelling weapon stats, most without limit, some capped ([wiki: Limit Break](https://vampire.survivors.wiki/w/Limit_Break) [wiki]).

The same effect in both layers, at maximum (values from the two wiki tables; the comparison is mine, and how the two layers combine is not verified):

| Effect | Permanent | Run item |
|---|---|---|
| Might | +25% | +50% (Spinach) |
| Armor | +3 | +5 |
| Recovery | +0.5 | +1 |
| Cooldown | −5% | −40% |
| Area / projectile speed / duration | +10% / +20% / +30% | +50% each |
| Move speed / luck / growth | +10% / +30% / +15% | +50% / +50% / +40% |
| Amount / revival | +1 / +1 | +2 / +2 |
| Greed (gold) / Curse (harder) | +50% / +50% | +50% / +50% |

One layer escapes these caps. A Golden Egg, which the run merchant sells repeatedly for 10,000 gold, permanently raises a random starting stat of one character; the count is effectively uncapped, some stats have hard caps, and a toggle disables the bonuses ([wiki: Golden Egg](https://vampire.survivors.wiki/w/Golden_Egg) [wiki]). When adding these bonuses, the developer wrote that future content would not expect players to have any of them, and would be balanced on the ordinary character stats and PowerUps, Curse excluded ([patch 0.6.1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4292505348840890032) [dev]).

### Hades

Permanent ([wiki: Mirror of Night](https://hades.wiki.gg/wiki/Hades:Mirror_of_Night) [wiki]):

- Each talent has its own rank cap, from 1 to 40. Ranks cost more as they go: Death Defiance (3 ranks) costs 30, 500 and 1,000 Darkness.
- Talents come in pairs and only one of a pair is active ([Nighty Night patch](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/2579938650942085981) [dev]); they can be switched freely at the mirror.
- Talents are unlocked in groups with a second currency (keys). A full refund costs 1 key. The same patch removed lowering single ranks and added the full refund.

Run: one Boon each for Attack, Special, Dash, Cast and Call; Boons last for the run ([wiki: Boons](https://hades.wiki.gg/wiki/Hades:Boons) [wiki]). I found no stated limit on other Boons.

### Rogue Legacy 2

This is the game here where the permanent layer carries the most power.

- **Rising cost.** "Labour costs" start once the Manor reaches a set level (raised from 18 to 20 in [v1.0.1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4348799082187664211) [dev]); from then on each purchase raises the price of the other upgrades ([wiki](https://rogue-legacy-2.fandom.com/wiki/Upgrades) [wiki, search]). The first game added 10 gold to every other upgrade per purchase ([wiki](https://roguelegacy.wiki.gg/wiki/Upgrades) [wiki]).
- **Money does not wait.** Unspent gold is taken at the start of the next run ([wiki](https://rogue-legacy-2.fandom.com/wiki/Charon) [wiki, search]); an upgrade, the Living Safe, keeps a limited share ([v1.0.1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4348799082187664211) [dev]).
- **Caps rise late.** Some Soul Shop caps were raised to help players far into New Game+ ([final update](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5133583642655037343) [dev]). Manor maximum ranks: **not verified**.
- **Run limit by budget.** Each relic uses up Resolve. As announced in development, a player starts with 125, nothing happens above 100, and Resolve can be upgraded ([2020-12 roadmap](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/3917534285230257711) [dev]); below 100, maximum health is reduced ([guide](https://steamcommunity.com/sharedfiles/filedetails/?id=2553205342) [2nd, search]). Manor upgrades such as the Archeologists Camp and Aerobics Class help get more Resolve ([v1.0.1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4348799082187664211) [dev]).

### Dead Cells

- **Permanent**, bought with cells ([wiki: Runes and upgrades](https://deadcells.wiki.gg/wiki/Runes_and_upgrades) [wiki]): healing flask in 4 tiers (5, 50, 150, 300 cells); gold kept on death in 5 tiers, up to 2,500; shop restock; item categories. Later tiers also require a number of unlocked items.
- **A cap tied to difficulty.** The forge that permanently improves gear quality has a maximum that depends on the difficulty level (on Normal the first rank reaches 100%, the second 50%, the third is closed) ([wiki: The Blacksmith](https://deadcells.wiki.gg/wiki/The_Blacksmith) [wiki]).
- **Run**: at most 3 mutations, one more allowed per area cleared; resetting them costs gold, 1,000 doubling to 8,000 ([wiki: Mutations](https://deadcells.wiki.gg/wiki/Mutations) [wiki]). Mutations must first be unlocked permanently.

### 20 Minutes Till Dawn

- Runes are bought with souls. The wiki describes 4 rows, one Sword and one Shield rune equippable per row, rows opening at 5, 10 and 15 ranks bought, and per-rune caps such as +2% damage per rank to +10% ([wiki: Runes](https://20minutestilldawn.wiki.gg/wiki/Runes) [wiki]).
- The developer announced a beta rework in which all purchased runes are active, because choosing runes beforehand fixed the build before the run began ([2024-10-28](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/6212245217911959733) [dev]). Whether it was released, and which rule the wiki describes: **not verified**.
- Run upgrades come in 25 trees where lower tiers gate higher ones ([wiki: Upgrades](https://20minutestilldawn.wiki.gg/wiki/Upgrades) [wiki]).

### Brotato and Slay the Spire: the limits are all in the run

- **Brotato**: most characters hold 6 weapons ([wiki: Weapons](https://brotato.wiki.spellsandguns.com/Weapons) [wiki]); many items have a maximum number of copies (a current beta lowers one from 5 to 4, [2026-11-17](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1849458702693592) [dev]).
- **Slay the Spire**: 3 potion slots, 2 at higher difficulty, one relic that adds more ([wiki: Potions](https://slaythespire.wiki.gg/wiki/Potions) [wiki]). Between runs, [Wikipedia](https://en.wikipedia.org/wiki/Slay_the_Spire) [2nd] describes unlocked characters, cards, relics and difficulty levels. I found no bought permanent power; no source I read states there is none.

### Typing roguelites

**Glyphica** ([developer wiki](https://alias.black/glyphica/wiki_english.html) [dev]):

- Augments are permanent, cost 50 to 500 coins earned in runs, and only a limited number can be equipped; the number of slots "var[ies] based on the selected Omen level" (the difficulty). Slot counts and the direction: **not verified**. Some list two prices, apparently two ranks (my inference).
- Some augments add a consumable (for example 2 Warheads, which clear nearby enemies with explosions) to the starting inventory.
- Run caps: 4 level-up weapons; shields 3 (4 with an upgrade); rerolls 5 (6 with an upgrade).
- A later update added permanent weapon upgrades bought with coins ([Update 12](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1840944183779543) [dev]). Their caps: **not verified**.

Others, from store pages only [dev]; no caps are stated beyond these:

| Game | Between runs | Notable |
|---|---|---|
| [Type to Survive](https://store.steampowered.com/app/5226670) (released 2026-11-17) | Permanent upgrades, refundable; 3 "chips" fitted before a run | 47 run upgrades; a "Super" clears the horde if a phrase is typed in time, and part of it for the correct letters |
| [KeyBreach](https://store.steampowered.com/app/4387710) (demo page) | Data Shards buy permanent performance upgrades | Shop pool with lock, reroll and ban; typed commands such as /NUKE and /BOMB |
| [Kinetype](https://store.steampowered.com/app/4556110) | Bytes buy permanent upgrades and shop items | Turn-based unless a hardcore mode is on |
| [Spell Wizard](https://store.steampowered.com/app/3389700) | Gems buy upgrades between runs | |

## 3. What keeps permanent upgrades from making a run trivial

### Optional rising difficulty

| Game | System | Range |
|---|---|---|
| Vampire Survivors | Curse: a PowerUp and items that make enemies faster, tougher and more numerous | PowerUp to +50%; no upper limit overall ([wiki](https://vampire.survivors.wiki/w/Curse) [wiki]) |
| Hades | Pact of Punishment, opened after a first win ([Wikipedia](https://en.wikipedia.org/wiki/Hades_(video_game)) [2nd]); chosen conditions add Heat | 63 Heat in normal mode ([wiki](https://hades.fandom.com/wiki/Pact_of_Punishment) [wiki, search]); rewards stop at a highest Heat ([patch](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/3384966595888900267) [dev]) |
| Dead Cells | Boss Stem Cells, switched on or off before leaving the start | 0 to 5; fewer heals, more cells ([wiki](https://deadcells.wiki.gg/wiki/Boss_Stem_Cells) [wiki]) |
| Rogue Legacy 2 | New Game+ and "Burdens" | Enemy scaling raised so veterans could "no longer coast to NG+10 simply by one-shotting every foe" ([Dragon's Vow](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/3936699406888660710) [dev]) |
| 20 Minutes Till Dawn | Darkness, unlocked one level at a time | 0 to 15, including one fewer upgrade choice ([wiki](https://20minutestilldawn.wiki.gg/wiki/Darkness) [wiki]) |
| Brotato | Danger, plus Nightmare | 0 to 5 and above ([wiki](https://brotato.wiki.spellsandguns.com/Danger_Levels) [wiki]; [announcement](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1832065502824117) [dev]) |
| Slay the Spire | Ascension, per character, any unlocked level selectable | 1 to 20, cumulative ([wiki](https://slaythespire.wiki.gg/wiki/Ascension) [wiki]) |
| Glyphica | Omens, rolled at random, rerollable without limit | 3 grades, up to 6 at once, more coins; includes longer words and damage per mistype ([wiki](https://alias.black/glyphica/wiki_english.html), [Update 11](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1834602721199089) [dev]) |

### Switching the permanent layer off

- **Refund all**: Vampire Survivors (free), Hades (1 key), Type to Survive; Rogue Legacy 2 added a House Rules option to reset the skill tree "if you ever feel your money was not well spent" ([Fabled Heroes](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4732747437224541251) [dev]).
- **Disable without refunding**: maxed PowerUps and Golden Eggs in Vampire Survivors (sources above).
- **Disable as a difficulty choice**: Hades' Routine Inspection turns off Mirror talents, three at a time from the bottom ([Nighty Night patch](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/2579938650942085981) [dev]).

### Help in the other direction

These are separate from both upgrade layers and openly make the game easier.

- Hades **God Mode**: always available, and tougher after each death ([FAQ](https://www.supergiantgames.com/blog/hades-faq/) [dev]); 20% damage resistance plus 2% per death to 80%, switchable at any time ([Inverse interview piece](https://www.inverse.com/gaming/hades-god-mode-interview) [2nd]).
- Dead Cells **Assist Mode**: continues, lower enemy health and damage; achievements stay on, but daily challenge scores are not registered ([Breaking Barriers](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/4474904295730084245) [dev]).
- Rogue Legacy 2 **House Rules**: enemy health and damage down to 25% ([v1.2.1](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/5138087875073702532) [dev]).
- Brotato sliders for enemy damage, health and speed ([wiki](https://brotato.wiki.spellsandguns.com/Danger_Levels) [wiki]); a run with environmental projectiles disabled or amplified is marked in its title ([announcement](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1832065502824117) [dev]).

## 4. Buying during a run

| Game | When | Paid with | Limits and price rises |
|---|---|---|---|
| Brotato | Shop after each wave (see 02) | Materials from the run | Price grows with wave number; rerolls dearer each time within a shop; free locking; item and weapon limits ([wiki: Shop](https://brotato.wiki.spellsandguns.com/Shop) [wiki]) |
| Hades | Charon's shop mid-region and in the chamber before the boss; Wells of Charon at random | Obols, lost on death | Well effects mostly last a set number of encounters (3 to 15) or until an event |
| Slay the Spire | Shop rooms on the map | Run gold | 3 potion slots; card removal 75, +25 each time; 10% dearer at high Ascension ([wiki: Merchant](https://slaythespire.wiki.gg/wiki/Merchant) [wiki]) |
| Dead Cells | Shops inside areas, not boss areas | Run gold | Restock up to 5 times per shop, +40% price each; flask refill 20,000 ([wiki: Shops](https://deadcells.wiki.gg/wiki/Shops) [wiki]) |
| Vampire Survivors | A merchant on the stage, one visit per run (again each cycle in Endless) | Gold, the same coin the PowerUps cost | Rare weapons 1,000 and only with a free slot; Golden Eggs 10,000, repeatable ([wiki: Merchant](https://vampire.survivors.wiki/w/Merchant) [wiki]) |
| Enter the Gungeon | Shop sometimes stocks "blanks", which erase enemy bullets | Run money | Topped up to 2 on each new floor; the wiki says no maximum held ([wiki: Blanks](https://enterthegungeon.wiki.gg/wiki/Blanks) [wiki]) |
| Glyphica | A consumable shop **before** a trial | Coins, the permanent currency | Stored and fired by typing the item's word ([Update 5](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1800991756273113), [Update 10](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1829528821309465) [dev]); the word is 4 letters ([Update 7](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1814309641405829) [dev]) |

Sources for Hades: [Charon](https://hades.wiki.fextralife.com/Charon_(NPC)) and [Consumables](https://hades.wiki.fextralife.com/Consumables) [wiki]; loss of Obols on death is [wiki, search] from [Charon's Obol](https://hades.wiki.fextralife.com/Charon's_Obol).

**The permanent ceiling bounding a run purchase.** Hades' Kiss of Styx replenishes 1 use of Death Defiance ([wiki](https://hades.wiki.fextralife.com/Kiss_of_Styx) [wiki]) and is offered only to a player missing a charge ([patch](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/3384966595888900267) [dev]), so my reading is that the shop refills what the permanent layer set and does not go past it. Dead Cells' flask refill works against a permanently bought number of charges in the same way (my inference from the two wiki pages).

**Consumables as a money sink.** Glyphica's developer presented the consumable shop as being better equipped and having "something else to spend all those coins on" ([Update 10](https://steamstore-a.akamaihd.net/news/externalpost/steam_community_announcements/1829528821309465) [dev]).

**The stop after a boss.** What the checked games do there:

- Slay the Spire gives a free choice of 1 of 3 boss relics ([wiki: Relics](https://slaythespire.wiki.gg/wiki/Relics) [wiki]).
- Dead Cells' passage after a boss area holds the permanent forge (cells) beside run services: mutations, gear reforging (gold) and healing ([wiki: Passage](https://deadcells.wiki.gg/wiki/Passage) [wiki]). Both layers are spent at one stop, with different currencies.
- Brotato's shop follows every wave, bosses or not; Hades places its shop **before** the boss. Whether Hades offers one just after a boss: **not verified**.

## What this suggests for setting the two ceilings (my inference)

Nothing here is measured on a typing game, and no source compares ceiling designs. These are suggestions for "What upgrades may do", "Points and the store" and "Bombs".

1. **Cap each effect twice.** For each effect, state a permanent maximum and a combined maximum (permanent plus this Round). Two separately capped layers still add up, and the sum is what decides whether a Round needs skill.
2. **Keep the permanent ceiling the lower one**, for every effect that eases the typing demand, as Vampire Survivors does for its shared effects. For example, permanent at most one step and the Round at most one or two more. The numbers are illustrations.
3. **Test the combined ceiling in typing terms.** With everything bought, work out the words per minute and Accuracy still needed to kill the Boss. A limit on that figure (for instance a smallest share of the Comfortable Pace) says more than a count of ranks. Spawning follows that pace, so slowing Enemies, removing them and forgiving Typos each need their effect counted.
4. **Limit by ranks, add slots only if wanted.** Rank caps are the simplest ceiling for a small set of effects. Equip slots (Glyphica, Type to Survive, Hades' pairs) add a second limit and a choice, worth it only if owning everything at once would be too strong. Rising prices only set how fast the store fills.
5. **Leave no uncapped permanent effect.** Golden Eggs show a repeatable purchase escaping every other cap, and Rogue Legacy 2 shows difficulty having to chase permanent power. Points spent forever should buy Round consumables or cosmetics, not lasting power.
6. **Balance the Round for no Upgrades.** Then it is winnable by typing alone and Upgrades are only margin. A per-Upgrade off switch or a free refund lets the owner compare, and the Round Summary can record which Upgrades were active, so results stay comparable.
7. **Comfortable Pace is already the difficulty lever.** Lowering it eases a Round without limit, outside both ceilings. Show it beside results. A separate system of rising difficulty looks unnecessary at first.
8. **Bombs need their own limit.** A bomb is neither an Upgrade (lasting) nor a Power (from a Power Enemy) as the glossary defines them. Settle the number held, whether any carry past the Round, and whether a permanent Upgrade may raise the number (capacity set permanently, filled by Round purchases, as with Kiss of Styx). A rising price per bomb within a Round has several precedents. Typing the challenge keeps the cost in skill, like Type to Survive's Super.
9. **Check where the bomb shop sits.** In the glossary the Boss wins the Round, so a shop only after the Boss serves only a continued Round. If "a boss" includes Mini-bosses, their Breaks are the stops. If bombs spend Round Points, decide whether spent Points still reach Total Points; sharing one pot makes the player trade permanent progress for help now, as Vampire Survivors' single gold does.

## Not verified, in one place

- Vampire Survivors: how permanent and run bonuses to one stat combine.
- Hades: Pact figures (search summary only); any limit on Boons beyond the five named slots; a shop just after a boss.
- Rogue Legacy 2: Manor maximum ranks; current Resolve numbers; whether True Rogue mode disables permanent upgrades.
- 20 Minutes Till Dawn: whether the rune rework shipped; whether rune prices are per rank or per row; any run shop.
- Glyphica: augment slot counts, augment and weapon upgrade rank caps, consumable prices and holding limit.
- The other typing games: caps and costs of their permanent upgrades; none was played or read beyond its store page.
- Brotato and Slay the Spire: explicit developer confirmation that there is no bought permanent power, or why.
- Several Fandom pages refused automated retrieval; only search summaries of them were used, marked above.
