# Word list sources

`words.txt` holds the Words of the game: one lowercase `[a-z]{3,14}` word per
line (3 to 14 letters), sorted by length and then alphabetically. It is
generated; do not edit it by hand. `tools/make-words.sh` rebuilds it from the
pinned inputs below, and `tools/check-words.sh` checks the committed file
without the network.

## Sources

- **SCOWL**, version 2 (the English Speller Database), by Kevin Atkinson:
  <https://github.com/en-wl/wordlist>, branch `v2`, revision
  `1e5b7d3a72f47a71da5d28686c1dd4b397178485` (2026-06-24). The words come from
  its database, built and queried with its own tools. Its licence and notices
  are in [`Copyright`](Copyright), copied from that revision.
- **LDNOOBW**, the "List of Dirty, Naughty, Obscene, and Otherwise Bad Words",
  English file `en`:
  <https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words>,
  revision `5faf2ba42d7b1c0977169ec3611df25a3c08eb13` (2020-07-13).
  © 2012–2020 Shutterstock, Inc., licensed under
  [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).
  It is used here only to remove words from the SCOWL selection; the list itself
  is not copied into this repository or the game.
- **`exclude.txt`**: the project's own exclusions, one word per line.

## Selection

SCOWL's `word-list` command with size 35 (its smallest), American spelling
(`A`), variant level 1 (the level of its default dictionaries),
`--wo-poses=abbr` (no abbreviations) and `--categories=` (no special
categories, which at this size means no Roman numerals). There is no frequency
filter: odd but real words stay.

## Filters

Every filter applies to every length.

1. Only entries that are `[a-z]{3,14}` as SCOWL writes them. Capitalised entries
   (proper nouns) are dropped, not lowercased, and so are entries with
   apostrophes, accents or other characters.
2. Words SCOWL tags `offensive-*` or `vulgar-*` are removed: any word so tagged
   in any sense, at any size or spelling, with the inflected forms of that sense.
3. Words in the LDNOOBW English list are removed.
4. Words in `exclude.txt` are removed.

The last two remove exactly the words they list: another form of a listed word
(a plural, say) stays unless it is listed too. `exclude.txt` therefore lists the other forms of each word it excludes (`ejaculate`, `ejaculated`, ...); the neutral words about sex or identity (`homosexual`, `heterosexual`, `hermaphrodite`, ...) are kept.
