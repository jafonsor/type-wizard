Type: grilling
Status: resolved
Blocked by:

# Shape of a Round

## Question

What should a Round of about 5 to 10 minutes look like from start to end?

- The player's comfortable words per minute, which anchors the pace targets. It was not given while charting; get it here, from a Round Summary or a typing test.
- How the slow, samey opening is fixed.
- Whether Tiers (Word length, rising every 100 Enemies) stay the backbone, and what happens to Tier 8, which currently never ends. At default settings it is only reached after about 11 minutes.
- Whether a Round has an end or stays endless.
- Waves: how bursts and breathers replace or sit on top of the spawn ramp.
- Where Mini-bosses and Bosses fall in the timeline.
- The choosable starting Tier: whether it is in, how it unlocks, and what it does to Points.

## Answer

Agreed with the owner, 2026-11-28.

### A Round from start to end

| Part | What happens |
|---|---|
| Opening | About 30 seconds of warm-up at 60 to 70% of the Comfortable Pace |
| Tiers 3 to 7 | About three Waves with short breathers, then a Mini-boss |
| Break | Once the Mini-boss and all other Enemies are dead, play stops on an empty field, with no time limit, until a key press |
| Tier 8 | About three Waves, then the Boss |
| Win | Killing the Boss wins the Round; the player then finishes or continues |

- Losing the last Life still ends a Round at any point.
- Continuing is the same Round: Lives, Streak and Points are kept, it stays in Tier 8, Waves and the pace keep rising, and a Mini-boss and a Break come at intervals until the last Life is lost. It still counts as won.
- The winning part lasts about 7½ minutes of play, Breaks not counted, so about 75 seconds per Tier.
- Mini-bosses end Tiers; there are none in the middle of a Tier.
- What a Break offers is open ("Upgrade stop or no stop").

### Pace

- A Round's difficulty is a target words per minute curve, as a share of the Comfortable Pace setting. The spawn interval follows from it and the Tier's Word length: `12 × Word length / target wpm` seconds.
- The curve rises from about 65% in the opening to about 130% in Tier 8. It rises across the Waves of each Tier, and each new Tier starts a little below where the last one ended. This replaces today's drop to half or less at each new Tier.
- The Comfortable Pace defaults to 40 wpm. The owner's own figure was not given.
- After a Round, the Round Summary suggests raising the setting by 5 wpm after a win, or lowering it by 5 wpm after a loss before Tier 6, and otherwise nothing. It changes only if the player accepts. The result is used, not the Round's words per minute, which the spawn rate limits.
- Rejected: working out the pace from past Rounds without asking (it drifts and rewards playing badly), and a chosen starting Tier as the fix for the opening.

### Rules this changes

- A Round can be won, and is no longer only ended by losing.
- A Tier ends when its Mini-boss and remaining Enemies are dead, not after a count of spawned Enemies.
- The pace curve replaces the spawn interval ramp ("Spawn interval at start/end").

The numbers above (warm-up, Wave count, Tier length, curve shares, the 5 wpm step) are starting values for the balancing still to come.

## Comments

- 2026-11-28. Partly replaced by "Bosses and Mini-bosses": every Tier ends with a Boss, Mini-bosses sit within Tiers, Breaks follow Bosses, continued Rounds bring Bosses too, and a winning Round is aimed at about 8 minutes.
- 2026-11-30. Partly replaced by "Balancing numbers": each of 18 Stages has a fixed pace instead of a Comfortable Pace curve; no warm-up, no continuing, no set Round length.
