# 03: Words up to 14 letters

**What to build:** The word list holds Words of 3 to 14 letters, from the same sources and filters. Play does not change yet.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 5)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] The list script and the check script cover 3 to 14 letters, running the script twice gives the same file, and the offensive word and proper noun filters apply to every length
- [x] The sources notes and the README describe the new lengths
- [x] The Word count per length and the change in wasm size are recorded under Comments and compared with spec section 5
- [x] The time from Play to the first Enemy in the first Round of a page load is measured before and after, and recorded under Comments here and on `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`
- [x] Rounds spawn only the lengths their Stages ask for
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

### Built (2026-12-01)

`tools/make-words.sh` takes `[a-z]{3,14}` in place of `[a-z]{3,8}`; sources, revisions and filters are unchanged. Two runs gave the same `words.txt` (sha256 `7d32c75b…`) and `Copyright` (unchanged from before). Its first 24,031 lines, which are all the Words of 3 to 8 letters, are byte-identical to the previous list. `check-words.sh` accepts up to 14 letters, fails on a length from 3 to 14 with no word, prints each length's count, and samples long words for the spelling, plural, proper noun and LDNOOBW rules. No rule of the app changed: Stages still ask for 3 to 8 letters (`StateTests`, "stages": three new cases).

### Counts

| letters | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | total |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| words | 473 | 1845 | 3422 | 5208 | 6645 | 6438 | 5310 | 3973 | 2552 | 1442 | 731 | 313 | 38352 |
| removed by filters | 4 | 15 | 12 | 17 | 9 | 4 | 3 | 3 | 4 | 1 | 0 | 0 | 72 |

Spec section 5 gives 38,352 in all and 5,310, 3,973, 2,552, 1,442, 731 and 313 for 9 to 14 letters: all seven match.

At 9 to 14 letters all 11 removed words are on the LDNOOBW list (`bestiality domination ejaculation fingering intercourse masturbation pornography sexuality shrimping snowballing undressing`). SCOWL's tags and `exclude.txt` name none of the candidates of those lengths, so `check-words.sh` has no long sample for the tags; `make-words.sh` still checks the list against the whole of both fetched sets.

### Wasm size (`frontend.wasm`, commit `0871061` to this one)

| | before | after | change |
|---|---|---|---|
| raw | 7,217,022 | 7,387,276 | +170,254 |
| gzip -9 | 1,751,762 | 1,807,333 | +55,571 |
| brotli -11 | 1,232,339 | 1,272,893 | +40,554 |

`words.txt` went from 179,207 to 340,309 bytes. Spec section 5 states no size.

### Time from Play to the first Enemy

Apple M1 Max, headless Chrome 158, the two builds' exported pages taking turns, 13 page loads each, a fresh profile for every load, 1280x720, default settings. Times in ms from the Play click to the first frame drawn that holds a Word, as range (median). "Later Rounds" are two more (Menu, Play) on each page (n=26). Load average was 4 to 9.

| | before (24,031 Words) | after (38,352 Words) |
|---|---|---|
| First Round after a page load | 825 to 852 (843) | 1,360 to 1,393 (1,379) |
| Later Rounds | 35 to 63 (42) | 35 to 54 (41) |
| First Round, with `?hook` | 79 to 110 (94) | 100 to 126 (118) |
| Later Rounds, with `?hook` | 39 to 71 (45) | 30 to 60 (42) |
| Navigation to a Play button that works | 214 to 233 (219) | 201 to 231 (214) |

So the longer list makes a player's first Enemy about 0.54 s later, once per page load. Details are on `.scratch/first-enemy-delay/issues/01-first-enemy-delay.md`.

### Offensive-looking words of 9 to 14 letters, for the owner

Nothing was added to `exclude.txt` and no filter changed. Found by searching the 14,321 new Words for stems of listed words and a hand-written list of others, so it is a selection, not a complete review.

- Other forms of listed or excluded words: `bloodying damnation damnedest ejaculations incestuous pornographic escorting snatching suckering`.
- Sexual: `copulation ejaculate ejaculated ejaculates ejaculating fornication necrophilia prostitute prostituted prostitutes prostituting prostitution promiscuity promiscuous lascivious seduction seductive seductions titillate titillated titillates titillating molesting perverted perverting testicles foreskins virginity impotence sensuality nakedness obscenest obscenity obscenities vulgarest vulgarity vulgarities`.
- Bodily or medical: `defecated defecates defecating excrement excreting castrated castrates castrating circumcise circumcised circumcises circumcising circumcision circumcisions menstrual menstruate menstruated menstruates menstruating menstruation`.
- Insults: `jackasses nincompoop nincompoops imbeciles cretinous stupidest retarding crippling drunkards savageries degenerate degenerated degenerates degenerating`.
- Neutral words about sex or identity: `homosexual homosexuals homosexuality homophobic bisexuals heterosexual heterosexuals hermaphrodite`.
- Violent: `genocides holocaust holocausts beheading strangled strangles strangling suffocate suffocated suffocates suffocating suffocation`.

### Browser check (build of this commit, headless Chrome 158)

- The builds before and after, driven with one seed, clock and input script (typing, Typos, Tab, blur, resize, a Round to its end and a second one): 527 recorded states, the stored Save and 146 screenshots are identical; the Start page differs only in `Words: 38352`.
- Real frames, quick settings, three one-minute Rounds through Stages 1 to 6 with typed Kills: the Start page shows `Words: 38352`; all 545 spawned Enemies (536 distinct Words) carried a line of `words.txt` of their Stage's length, none longer than 8 letters. No console error besides the local server's missing `favicon.ico`.

### Review (2026-12-01)

- Gates, with a forced rebuild of our derivations: `common-test` 589 cases, `renderer-test` 36, no failures, no warnings in our modules.
- `tools/make-words.sh` run again at review gave the committed `words.txt` (sha256 `7d32c75b…`); `check-words.sh` rejects the list cut at 8 letters.
- With a spawn made to fall back to a longer length on purpose, 6 cases fail.
- The time to the first Enemy was measured again, 5 loads per build: median 844 ms before and 1,381 ms after.
