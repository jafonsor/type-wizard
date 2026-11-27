# Better Words: spec

Decided on 2026-11-26, after the author played the game: the Words are unrecognisable, and two Words on screen too often start with the same letter. Vocabulary is in `GLOSSARY.md` (Available Letter and Repeated Letter are new). Where this spec disagrees with `.scratch/type-wizard/spec.md` (section 10 and the `wordLookahead` setting), this one wins.

## 1. A real word list

The cause of the gibberish: `frontend/words/words.txt` is still the placeholder of 400 made-up strings. The list decided in `.scratch/type-wizard/issues/10-dictionary-pipeline.md` was never built. Build it.

- **Source:** SCOWL v2 (`en-wl/wordlist`, branch `v2`), size 35, US spelling, abbreviations excluded.
- **Filtering:** keep `[a-z]{3,8}`. Remove words SCOWL tags `offensive-*` or `vulgar-*`, the LDNOOBW English list, a project-owned exclude file (starting with `god`, `hell`, `damn`, `crap`, `balls`, `bloody`), and Roman numerals (`xci`, `xcix` and the like).
- **No frequency filter.** Odd real words are acceptable (decided; a list cut to frequent words was offered and declined).
- **Pipeline:** an offline script, `tools/make-words.sh`, writes the committed `words.txt` (one word per line, sorted by length). SCOWL's `Copyright` text and a rewritten `SOURCES.md` sit beside it, with credit for LDNOOBW (CC BY 4.0). The game build needs no network.
- **Embedding:** unchanged (`file-embed`, the three rules in `Frontend.Words`).

Decided by the author on 2026-11-27: asked whether to filter more offensive words (see ticket 01, "For the author"), the answer was "not for now". The word list and its filters are unchanged.

Decided by the author on 2026-11-27: having both spelling variants of a word in the list (`donut` and `doughnut`) is fine.

Decided while building the list (ticket 01):

- **Revisions:** SCOWL `v2` at `1e5b7d3a72f47a71da5d28686c1dd4b397178485`, LDNOOBW at `5faf2ba42d7b1c0977169ec3611df25a3c08eb13`. "Offline" means outside the game build: `tools/make-words.sh` fetches both when it runs.
- **SCOWL query:** its own `word-list` command, size 35, spelling `A`, variant level 1 (the level of its default dictionaries), `--wo-poses=abbr`, `--categories=`. The last drops the `roman-numerals` category (the only one at size 35); real words such as `mix` and `civic` have ordinary entries and stay.
- **Tags:** a word SCOWL tags `offensive-*` or `vulgar-*` in any sense, size or spelling is removed.
- **Exact words:** LDNOOBW and `frontend/words/exclude.txt` remove only the words they list. Other forms (plurals and the like) stay; excluding one is the author's call.
- **Checks:** `tools/check-words.sh` checks the list (shape, order, no repeats, exclusions, Roman numerals, samples of each filter); the script runs it before writing, and it runs alone on the committed file.
- **Size:** the result is 24,031 words (not the 19,000 the research estimated).
- **Start-up:** `Game.Words.mkWords` must not be quadratic in the list's length.

Research, including licences and approximate counts: `.scratch/type-wizard/research/03-word-list-source.md`.

## 2. Start letters

A start letter is the first letter of a Word. The rule covers all Words on screen, of every Tier. It replaces the first-letter lookahead.

On each spawn, the new Enemy's Word has the current Tier's length and is chosen like this:

1. **Available Letters.** Take a Word of the Tier's bag that starts with any Available Letter. This picks letter and Word in one step, so a letter with more Words comes up more often.
2. **Otherwise, repeat a letter.** Among the letters that start exactly one Word on screen, take the letter of the Enemy closest to the Player, measured at the moment of the spawn (a tie goes to the earlier spawn, as for Focus). Take a Word of the bag with that letter.
3. A letter with no Word of the Tier's length that is not already on screen is skipped: in step 2, the next closest Enemy's letter is tried. Step 2 also applies when Available Letters exist but none of them has such a Word.
4. **Limit.** A letter never starts more than two Words on screen. If no letter can be used, nothing spawns.

**Release.** A Word leaves the screen at its Kill. When one of the two Words of a Repeated Letter leaves, the letter is no longer repeated and may be repeated again. It becomes available when no Word on screen starts with it. All of this follows from the Words on screen, so no separate record of letters is needed.

**The bag.** There is one bag per Tier: the Words of its length still to draw, all of them at the start of a Round.

- **Random pick.** A spawn takes a Word at random from the bag's Words that fit (an allowed start letter, not on screen), each with the same chance.
- **Recent draws.** The 10 latest draws of the Tier (at most the length's Word count less one) are not taken while another of those Words fits (best effort).
- **Refill.** When the bag holds no Word that fits but the Tier's list does, only the Words of the letters being tried go back into it; every other letter's Words in the bag stay as they were. No Word is in the bag twice. So a Word comes back only after every other Word of its start letter and length has been drawn, except where the others are on screen.

Decided by the author on 2026-11-27, after the review of tickets 01 and 02 (ticket 03). It replaces "the next Word in the bag", which made a letter freed by a Kill tend to come straight back, and the reshuffle of the whole bag, which made recently seen Words return early on a crowded screen. Asked "Should a killed letter stop coming straight back?" (recommended: a random word from the pile among those with an allowed letter) and "Should crowded screens avoid early word repeats?" (recommended: return only the needed letter's words to the pile), the author answered "I agree" to both.

Decided while building (ticket 03):

- **Words on screen stay out of a refill.** One put back while on screen could return, after its Kill, before the other Words of its letter. It comes back with its letter's next refill.
- **Only recent draws fit.** One of them is taken at random, each with the same chance. A refill happens only when the bag holds no Word that fits, so a recent Word in the bag is taken before any Word of another letter goes back.
- **"After every other Word"** is counted from one refill to the next: a letter's Words are all drawn (or on screen) before any of them goes back. The order differs from one time to the next, so a Word can be the last drawn before a refill and the first after it (with `z`, two Words of three letters, the same Word twice running).

**Resuming.** While nothing can spawn, at most one spawn is owed. It happens as soon as a Word can be drawn, and the next one follows a full spawn interval later. Missed spawns are not released in a burst. Tier counters advance only on real spawns.

With the real list hardly any Word starts with "x", so the limit is about 50 Enemies on screen. The Player is expected to die long before that.

**Setting removed.** `wordLookahead` ("Word lookahead") goes, with its field and range. A saved settings record that still holds it loads, ignoring the key; the settings version does not change.

Decided while building (ticket 02):

- **"At the moment of the spawn"** is after the Enemies have moved in that Tick; distances are compared as for Focus (to a millionth of a unit, then the earlier spawn).
- **Paused.** A paused Round makes no spawn, an owed one included; the first running Tick that can draw a Word does.

## Unchanged

No two equal Words on screen. The closest Enemy wins when a key matches several Words. Selection is deterministic for a seed, and the word list is a parameter of `step`. How Words are drawn does not change.

## Out of scope

Frequency weighting, non-English or custom word lists, changes to spawn timing or Tier size.
