Labels: wayfinder:map

# Map: Fun mechanics

## Destination

A decision-complete spec at `.scratch/fun-mechanics/spec.md` for the next version of Type Wizard: which new mechanics are in, how each behaves and how they work together, ready to slice into implementation tickets. Any candidate mechanic may end up rejected.

## Notes

- Domain: the typing game described in `GLOSSARY.md`; current rules are in `.scratch/*/spec.md`, `docs/adr/` and the README. Use the glossary's terms exactly (Round, not "run"; Stage, not "level").
- Renamed by the owner, 2026-11-29: Tier is now Stage, the between-Stage Shop is the Trader Outpost, and the permanent Store is the Hangar. Round keeps its name. Earlier tickets and the current code use the old names; the spec lists the renames.
- Stages are numbered 1 to 18 since "Balancing numbers" (6 before it). Tickets resolved before "Starting Tier and the old Tier settings", and the notes under "Settled while charting", number the first six 3 to 8: take 2 off.
- Skills: grilling tickets call `grilling` and `domain-modeling`; prototype tickets call `prototype`; research tickets call `research`.
- The theme of the game changes to space (owner, 2026-11-29); what that covers is "Space theme".
- Planning only: the map ships no game code. Prototypes are rough and throwaway, and only for questions that need play to answer.
- Training wins over fun. Fun is there to make the player practise more: no mechanic rewards sloppy typing or replaces typing skill. Upgrades may make a Round more forgiving or more rewarding within that limit.
- The owner is the main player. Other visitors to the deployed page only need sensible defaults.
- The problem to solve: a Round feels samey, with a slow warm-up and then little change except longer Words.
- A Round has no target length since "Balancing numbers": it lasts about 5½ minutes at 40 wpm and about 20 for someone who beats it.
- Any current rule may change if a mechanic needs it (the Streak carrying between Rounds, Lives, the Tier ramp, Total Points only growing, lowercase-only Words). The spec lists every rule it changes.
- Every balance number is a setting with a description (ADR 0005), in a playtesting page that only a local build has; changed defaults need no migration (ADR 0007).
- Research findings go to `.scratch/fun-mechanics/research/<name>.md`. No research branch, commit or push.

### Settled while charting

- Candidates on the map: an end-of-Round store, an upgrade stop during a Round, a reward for holding a words-per-minute pace, symbol and capital-letter Enemies, Power Enemies (a Kill triggers an effect), Bosses (several Words, ending a Tier), Mini-bosses (several Words but fewer, during a Tier), Waves (bursts and breathers) and a choosable starting Tier.
- Spawning caps the words per minute a player can sustain. At default settings the pace needed to keep up runs from `12 × Word length / spawn interval`: 18 to 51 wpm over Tier 3 (about the first 2¼ minutes), falling at each new Tier, up to 137 wpm at the end of Tier 8's ramp (about 13½ minutes), where it stays.

## Decisions so far

<!-- one line per resolved ticket: gist + link -->

- [Typing trainers and consistency](issues/01-research-typing-trainers.md): no shared definition of consistency, no examined tool pays for holding a pace, weak keys are found by time and errors, and no controlled study backs pace carets, consistency rewards or adaptive weak-key practice.
- [Rewards without breaking flow](issues/02-research-rewards-without-breaking-flow.md): options range from held or instant power-ups to a player-opened level-up (Glyphica), an immediate pause (Vampire Survivors) or an end-of-wave choice (Brotato); lab work favours interrupting at breakpoints, with a short warning.
- [Typing symbols and capitals in the browser](issues/03-research-symbols-and-capitals.md): `event.key` is layout independent; capitals and ``! % ( ) + , - . / : = ? _`` are the safe set, others need AltGr, Option or dead keys on some layouts; `keys.js` currently drops macOS Option symbols.
- [Shape of a Round](issues/04-shape-of-a-round.md): Tiers 3 to 8 as Waves, each of 3 to 7 ending in a Mini-boss and a Break, Tier 8 in a Boss that wins the Round (about 7½ minutes), then optional continuing; spawning follows a pace curve scaled by a Comfortable Pace setting (default 40 wpm). Its Mini-boss, Boss, Break and length points are replaced by "Bosses and Mini-bosses".
- [Roguelite upgrade layers](issues/14-research-roguelite-upgrade-layers.md): the checked games limit permanent and in-run upgrades separately (rank caps and rising prices against slot counts), guard permanent power with optional difficulty, refunds or off switches, and none was found selling bombs for run money right after a boss.
- [What upgrades may do](issues/05-what-upgrades-may-do.md): Enemies are removed only by typing and every Typo counts; effects may forgive or add Points but never touch spawn pace or Streak; store Upgrades are permanent, stop Upgrades last the Round and Powers a moment, all capped; Bombs, bought in Breaks and fired by a typing challenge, are in. Its rules that a Typo stops a Bomb and nothing bought speeds up the Streak are replaced by "Bombs".
- [Bosses and Mini-bosses](issues/06-bosses-and-mini-bosses.md): 5 Mini-bosses (2 Words each) within each Tier and a Boss (5 to 10 Words) ending it, then a Break with a Shop; up to 3 Words shown and typed in order, each paying like a Kill; they are slower, pushed back by their Hits, and a winning Round is about 8 minutes.
- [Power Enemies](issues/07-power-enemies.md): 2 per Tier, ordinary one-Word Enemies that fire at the Kill if never mistyped (restore a Life, freeze, push back or double Points), sized by one Round-long Charge (its rules are in "Rewarding a steady pace", which replaces the steady rhythm described here).
- [Upgrade stop or no stop](issues/08-upgrade-stop-or-no-stop.md): nothing interrupts a Tier; each Break's Shop sells all four Upgrades and, while a Life is empty, a restore, for Round Points, bought by typing and left with Enter; an extra maximum Life arrives empty.
- [Points and the store](issues/09-points-and-the-store.md): Points pay for the Shop and end with the Round; Bolts, awarded by 4 Bolt Enemies per Tier in place of Points, pay for a typed Store of the four Upgrades (ranked, switchable, no refunds); Total Points is removed and the Bonus stays uncapped.
- [Rewarding a steady pace](issues/10-rewarding-a-steady-pace.md): no target speed; the Charge is a bottom bar that correct letters fill and that drains faster the higher it stands, with 4 Charge Levels read from a Sticky Fill that lingers before sliding down, setting how strong Powers are.
- [Symbol and capital Enemies](issues/11-symbol-and-capital-enemies.md): Mini-boss and Boss Words start with a capital and case must match; Comets are fast symbol Enemies (Shockwave, Freeze, Jackpot) whose Kill affects nearby Enemies within a radius set by the Charge Level, unlocked in the Hangar, bought with ranks in the Trader Outpost, about 2 per Stage.
- [Starting Tier and the old Tier settings](issues/13-starting-tier-and-old-tier-settings.md): no later start; Stages are numbered 1 to 6; Stage length, opening pace and final pace settings replace First Tier, Last Tier, Enemies per Tier and both spawn intervals; the warm-up comes on top of Stage 1.
- [Bombs](issues/15-bombs.md): up to 2 held, rising price, fired with Enter into a Bomb Challenge of 10 Words on a paused field; speed against the Comfortable Pace sets a circle's radius, a Typo fires it at the lowest range, and the challenge's Words build the Streak so a clean one pays more per removed Enemy.
- [Space theme](issues/17-space-theme.md): calm pixel art at one fine pixel for everything, text in a bitmap font; ships for the Player and Enemies (darts in Stage colours, diamond and hexagon hulls), round-headed Comets, a Charge of squares, a hex nut for the Bolt and stars for the dot grid; all names stay.
- [How Mini-bosses and Bosses look](issues/16-how-bosses-look.md): up to 3 Words stacked under the hull (read-ahead ones dimmer), a square per hidden Word, diamond and hexagon hulls 1.5 and 2.5 times a dart's width whose plates dim per Word and whose core shrinks; the Cursor surrounds the hull, and the Camera and spawning make room for the top Word only.
- [Balancing numbers](issues/18-balancing-numbers.md): 18 Stages with fixed paces from 20 to 200 wpm replace the Comfortable Pace, Words grow to 12 letters (14 on Mini-bosses and Bosses), Extra Enemies join from Stage 11, winning ends the Round and the Furthest Stage is kept; all strengths and prices have starting values, and how much Upgrades help in total is not set. Replaces pace, length and count rules in "Shape of a Round", "Bosses and Mini-bosses", "Starting Tier and the old Tier settings", "What upgrades may do", "Rewarding a steady pace" and "Bombs".
- [Settings and saved progress](issues/19-settings-and-saved-progress.md): settings are a playtesting tool only a local build has, covering every balance number, applied live to a paused Round, with a diff summary and a "Copy defaults file" button; the deployed page uses code defaults, and progress gains Bolts, Hangar state, the Furthest Stage and a win, protected from silent wiping.
- [HUD and Round screens](issues/20-hud-and-round-screens.md): Points, Bolts and Bombs sit top left, Stage progress top centre, Lives and Streak Meter on the Player and the Charge at the bottom; menus keep the ship in the middle and are moved through by typed words with hints, winning has its own screen, and only the field is zoomed out while the Bomb range stays.
- [Drawing the pixel art](issues/21-drawing-the-pixel-art.md): every screen shows the same view (35 units by default) with pixel edges blended, the HUD and menus keep a larger fixed pixel, ships are pre-made images for 64 directions, player-facing screens are drawn on the canvas, each Stage colour covers three Stages, and the longer approach is accepted.
- [Words that buy items](issues/22-words-that-buy-items.md): `hull`, `ward`, `drag` and `loot` buy the four Upgrades, `repair` a restored Life, and `bomb`, `shockwave`, `freeze` and `jackpot` their namesakes; a word is the same in the Trader Outpost and the Hangar, and one word buys a Comet kind and then its ranks.
- [Introducing new mechanics](issues/23-introducing-new-mechanics.md): newcomers only need to avoid getting stuck and nothing interrupts play; the one introduction is a "HOLD SHIFT FOR CAPITALS" line, shown each time a lowercase letter matches only a capital Word, and other mechanics are discovered by playing.
- [Assembling the spec](issues/24-assembling-the-spec.md): the [spec](spec.md) is ready to slice into implementation tickets, built in 10 playable steps (groundwork and the pixel field first, then Stages through to Comets); Points and Bolts fractions carry over within a Round, and menus take clicks as well as typed words.

## Not yet specified

## Out of scope

- Quantifying how much Upgrades help in all (such as how many Stages further a fully upgraded player gets): the owner ruled on 2026-11-30 that they are there to help and the amount is not set on this map.
- Audio and sound effects.
- Touch and mobile input.
- Accounts, server-side logic and leaderboards.
- Goals, challenges and personal records: the store already gives long-term goals. The one exception is the Furthest Stage ("Balancing numbers").
- Enemy movement variety beyond Comets (slow or splitting Enemies, further fast ones): it overlaps with Bosses and Power Enemies and makes a steady pace harder to judge.
- [Weak-key training](issues/12-weak-key-training.md): ruled out by the owner on 2026-11-29, before any of it was designed.
