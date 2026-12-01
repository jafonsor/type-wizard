Type: prototype
Status: resolved
Blocked by: 02, 04, 05

# Upgrade stop or no stop

## Question

How should a player choose upgrades during a Round without losing the typing flow, if at all?

Compare by playing: a pause with a choice (as in Vampire Survivors), a choice made by typing while play continues, a choice offered only in a breather or after a Boss, and no in-Round choice. The answer says which one is in, what triggers it, how often, and how many options it offers.

## Answer

Agreed with the owner, 2026-11-29, after playing the [prototype](../prototypes/08-upgrade-stop/index.html).

### When

- Nothing interrupts a Tier: stopping mid-Tier is annoying because it breaks the flow of typing. Rejected: a pause every N Words, a typed offer while play continues, a pause in a breather, and no in-Round choice.
- Upgrades are offered only at the Break after each Boss: five times in a winning Round, and at every later Break in a continued one.

### What the Shop sells for Round Points

| Item | Offered | Limit |
|---|---|---|
| Upgrades: maximum Life, Grace Period, slower Enemy movement, more Points | All four at every Break, no random selection | As many as are affordable, each up to its maximum; each rank costs more than the one before |
| Restore a Life | Only while a Life is empty | Fills one empty Life per purchase |
| Bombs | Every Break | Decided in "Bombs" |

### How

- An item is bought by typing its word. The Break ends on Enter.
- Shop typing counts towards neither Streak, Bonus, words per minute nor Accuracy, and a Typo there costs nothing.

### Lives

- An extra maximum Life bought at a Break arrives empty. The Shop or the restore-a-Life Power Enemy fills it.
- A permanent Life bought in the Store starts each Round filled.

### Rules this changes

- A Break ends on Enter, not on any key press.
- Round Points buy Upgrades and restores as well as Bombs.
- The Shop and a Power Enemy can both restore a Life, which replaces "no source hands out another's kind" for restores.

Prices are for balancing, with at least one Upgrade affordable at the first Break. Whether spent Round Points still count towards Total Points belongs to "Points and the store".

Glossary updated: Life, Shop.

## Comments

- 2026-11-28, from the owner during "Shape of a Round": Vampire Survivors shows an upgrade menu at every level; a Round could be made of several smaller parts, which would give such points. This is a lean to test, not yet the decision.
- 2026-11-28, from "Shape of a Round": a Break (empty field, ends on a key press) now follows each Mini-boss, and a continued Round has Breaks at intervals.
- 2026-11-28, from "What upgrades may do": a stop may offer extra maximum Life, longer Grace Period, slower Enemy movement and more Points, each lasting the Round and capped. Every Break also sells Bombs for Round Points, whether or not Upgrades are offered.
- 2026-11-28, from the owner during "Bosses and Mini-bosses": every Tier ends with a Boss and a between-Tier shop then shows. Breaks follow Bosses, not Mini-boss kills. What the shop sells besides Bombs is still to decide here.
- 2026-11-28. Prototype built, waiting for the owner to play it: [upgrade stop prototype](../prototypes/08-upgrade-stop/index.html) (throwaway, uncommitted; edit `template.html` and run `build.py` to change it). Variants: A pause every N Words, B typed offer while play continues, C pause in a breather, D at the Break only (free pick, or bought with Round Points), E none. All numbers in it (ranks, strengths, prices, offer frequency) are placeholders, not decisions. Left out: Power Enemies, Charge, Bombs, the Camera.
- 2026-11-29, from the owner after playing the prototype: D (Upgrades at the Break only) is clearly the winner; interrupting mid-Tier is annoying because it breaks the flow of typing.
- 2026-11-29, from the owner: the extra maximum Life taken at a Break arrives empty and has to be mended. How it is mended is still being asked.
- 2026-11-29, agreed with the owner: Upgrades are bought in the Shop with Round Points, next to Bombs; an item is bought by typing its word and the Break ends on Enter; Shop typing counts towards nothing and its Typos cost nothing; a permanent Store Life arrives filled at Round start. Also agreed: only the restore-a-Life Power Enemy mends, with no mend in the Shop. The owner added "don't let the player buy restores if there is no life to restore", which conflicts with that and is being clarified.
