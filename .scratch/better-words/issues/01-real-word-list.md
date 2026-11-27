# 01: Replace the placeholder with a real word list

**What to build:** Every Word on screen is a real English word. A script in the repo produces the list from SCOWL and the filters, and the result is committed.

**Source:** `.scratch/better-words/spec.md` (section 1)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] `tools/make-words.sh` writes `frontend/words/words.txt` from SCOWL v2 size 35, US spelling, abbreviations excluded
- [x] The upstream inputs are pinned to exact revisions, and running the script twice gives the same file
- [x] Every line matches `[a-z]{3,8}`, the file is sorted by length, and no word repeats
- [x] SCOWL `offensive-*` and `vulgar-*` words, the LDNOOBW English list, the project exclude file (committed, starting with `god`, `hell`, `damn`, `crap`, `balls`, `bloody`) and Roman numerals are absent
- [x] No proper nouns: capitalised entries are dropped, not lowercased
- [x] SCOWL's `Copyright` text is committed beside the list, and `SOURCES.md` describes the sources, revisions, filters and the LDNOOBW credit, with no placeholder wording
- [x] The README no longer calls the list a placeholder
- [x] The game build needs no network, and `common-test` and `renderer-test` pass
- [x] The word count per length 3 to 8 and the wasm size change are recorded under Comments
- [x] Verified in a real browser: the Start page's `Words: N` equals the file's line count, and spawned Words are lines of the file

## Comments

### Built (2026-11-26)

`tools/make-words.sh` fetches SCOWL `v2` at `1e5b7d3a72f47a71da5d28686c1dd4b397178485` and LDNOOBW at `5faf2ba42d7b1c0977169ec3611df25a3c08eb13`, builds SCOWL's database with its `combine.py`, lists words with its `word-list` command, filters, runs `tools/check-words.sh` on the result and only then writes `frontend/words/words.txt` and `frontend/words/Copyright`. Query and filter decisions are in the spec, section 1.

### Criterion to mechanism

| Criterion | Mechanism |
|---|---|
| Script, SCOWL v2 size 35, US, no abbreviations | `make-words.sh`: `word-list 35 A 1 --wo-poses=abbr --categories=`. `check-words.sh` fails on `rpm`, `colour`, `centre`, `theatre`, `grey`, and without `color`, `center`, `theater`, `gray` |
| Pinned; twice gives the same file | Full commit hashes in the script, `HEAD` compared after fetch; `SOURCES.md` must name them. Three runs (two with Python 3.14.7, one with `/usr/bin/python3` 3.9.6) gave `words.txt` sha256 `f7e54e534c03a6a0a87c506b659e235cc3b3a50e0442b2637e1487e94c149a1d` and the same `Copyright` |
| `[a-z]{3,8}`, sorted by length, no repeats | `check-words.sh` (also alphabetical within a length, final newline) |
| Tagged, LDNOOBW, exclude file, Roman numerals absent | `make-words.sh` passes the fetched tag and LDNOOBW sets to `check-words.sh`, which fails on any of them or of `exclude.txt`; an empty set fails the script. Roman numerals: any well-formed numeral but `mix` fails; `mix`, `civic`, `civil`, `mimic`, `vivid` must be present. The committed file alone (`tools/check-words.sh`, no network) checks `exclude.txt`, the numerals and samples (`bugger`, `buggers`, `sex`, `nude`), not the whole of the two fetched sets |
| No proper nouns, not lowercased | The script keeps only entries that already match `[a-z]{3,8}` and never changes case; `check-words.sh` fails on `london`, `monday`, `paris` |
| Copyright and `SOURCES.md` | `frontend/words/Copyright` (copied by the script from the pinned checkout), `frontend/words/SOURCES.md` |
| README | Layout line and "Word list" section rewritten |
| No network in the build; tests | The build embeds the committed file (`Frontend.Words` unchanged). `common-test`: 452 cases, 0 errors, 0 failures; `renderer-test`: 36, 0, 0. `nix build .#haskell-nix` recompiled `Game.Words` and `Frontend.*` (wasm and native) with no warnings. The test build shows 11 warnings in `SceneTests.hs` and `AnimationTests.hs`, which this ticket does not touch |
| Counts and wasm size | Below |
| Real browser | Below |

`check-words.sh` was tried on 27 broken copies of the list or its inputs (capital, wrong lengths, CRLF, blank line, repeat, wrong order, no final newline, each of the six excluded words, numerals, `mix` or `civic` dropped, a British spelling, a plural dropped, a bad exclude line, an extra banned word, empty files): all failed it.

### Counts

| letters | 3 | 4 | 5 | 6 | 7 | 8 | total |
|---|---|---|---|---|---|---|---|
| words | 473 | 1845 | 3422 | 5208 | 6645 | 6438 | 24031 |

SCOWL gives 24,092 candidates; 61 are removed (53 by LDNOOBW, `bugger buggers crap` by tags, the six of the exclude file, `crap` being in two). `--categories=` drops 55 Roman numerals of 3 to 8 letters. No Word starts with `x`.

The research's 19,036 is low. A rough parse of SCOWL's `scowl-pre.txt` gives 24,707 for size 35 (US or unmarked lines), and 17,408 if the derived forms on its `- <pos>` continuation lines are skipped, so the research most likely missed many of those (its parser is not in the repo). Spot checks: `color` and not `colour`, `dogs`, `walked`, `walking`. All but 6 of the 24,092 candidates are in the 24,707.

### Wasm size (`frontend.wasm`, placeholder to this commit)

| | before | after | change |
|---|---|---|---|
| raw | 6,933,672 | 7,136,605 | +202,933 |
| gzip | 1,676,210 | 1,751,591 | +75,381 |
| brotli | 1,165,450 | 1,215,353 | +49,903 |

`words.txt` went from 2,549 to 179,207 bytes.

### Pre-flight findings: the word path in the browser

`mkWords` was quadratic twice: `nub`, and `IntMap.fromListWith (flip (<>))`, which appended each Word to the end of its bucket (paid when a bucket was first walked, at its Tier's first spawn). It now uses `nubOrd` and builds each bucket back to front. Behaviour is unchanged (new test: list order inside a bucket). It runs at the first spawn of the first Round (`gameWords` is lazy), not at app start.

Headless Chrome 158, Apple M1 Max, three runs each, Tiers 3 to 8 with ten Enemies each and a spawn every 0.5 s. The update interval is the time between changes of the drawn instance data; each Tier row is the interval in which that Tier's first Enemy appeared. In the long ones (real list, old code) frames kept being drawn but the game did not advance.

| ms | placeholder, old code | real list, old code | real list, new code |
|---|---|---|---|
| Play to first Enemy, first Round | 555 to 594 | 10,069 to 10,730 | 1,466 to 1,513 |
| update interval, median | 33 | 33 | 33 |
| first spawn of Tier 4 | 32 to 35 | 720 to 767 | 14 to 50 |
| first spawn of Tier 5 | 33 to 34 | about 5,700 | 15 to 50 |
| first spawn of Tier 6 | 32 to 34 | about 9,770 | 67 to 68 |
| first spawn of Tier 7 | 30 to 34 | about 12,418 | 65 to 66 |
| first spawn of Tier 8 | 13 to 16 | about 9,335 | 48 to 51 |

- Left over: in the first Round after a page load the first Enemy comes about 0.9 s later than with the placeholder, once; later Rounds of the same page took 537 and 599 ms.
- Reshuffle in `drawWord`: it runs at each Tier's first spawn (empty bag) and when a bag runs out. With buckets of 5,200 to 6,600 the update that spawns it takes 48 to 68 ms instead of 33, so up to about 35 ms extra (one or two frames at 60 Hz), once per Tier per Round. Selection is not changed.
- Page load: the app was running 160 to 190 ms after navigation and the longest main-thread gap was 90 to 100 ms in all three builds.
- The rest of the word path does not grow badly with the bucket: between reshuffles a draw reads only the front of the queue, the on-screen set is built from the Enemies, and the page compares only `roundResult` and `paused`, never whole game states (which hold the bags).

### Browser check (build of this commit, `?hook`)

The Start page shows `Words: 24031`, the file's line count. 285 Enemies spawned over three Rounds (30 in each of Tiers 3 to 7, 135 in Tier 8; 283 distinct Words): every Word is a line of the file, has its Tier's length, and no two on screen were equal. Typing one (`ice`) made a Kill. The only console error was the local server's missing `favicon.ico`. The script is outside the repo (session scratchpad, `t01-scripts/browser.mjs`).

### For the author

Nothing was added to `exclude.txt`. To decide:

- Forms of excluded words that survive, since the lists match whole words: `anuses asses bastards bitched bitching bloodied bloodier bloodies butted butting butts cocked cocking damned damning damns faggots gods groped gropes groping hornier horniest kinkier kinkiest nuder nudes nudest orgies penises pussier pussies pussiest raped rapes rapists rectums sexed sexes sexing sluts smuts snatched snatches spunks sucked sucking vaginae vaginas whores` (`escorted`, `escorts` too, harmless in most senses).
- Others no filter lists, that may be unwanted: `chink chinks dyke dykes retard retarded retards midget midgets cripple crippled cripples queer queers moron morons imbecile cretin idiot idiots lunatic breast breasts booby bum bums jerk jackass prick pricks knob knobs poop poops testicle urinate urine vaginal genital rectal sexism sexist harlot sissy lynch lynched slave slaves savage savages oriental`.
- Harmless words LDNOOBW removes: among others `butt escort erotic nude nudity sex sexual suck sucks snatch bondage`.
- Odd but real entries that stay (no frequency filter): `betcha dunno gimme gonna kinda lemme sorta wanna multi inasmuch insofar`.
- SCOWL's notice is committed beside the list; the deployed site does not serve it.

Decision (2026-11-27): asked whether to filter more offensive words, the author answered "not for now". The word list, `exclude.txt` and the filters are unchanged.

### Review (2026-11-26)

Run again on this commit by the reviewer:

- `tools/make-words.sh` gave the same `words.txt` (sha256 `f7e54e53…`) and a clean tree. With and without `--categories=`, the SCOWL output differs only by Roman numerals.
- `common-test` 452 cases and `renderer-test` 36, 0 failures; `nix build .#haskell-nix` ok. `common` and `frontend` were recompiled for native and wasm with `--rebuild` on their derivations (a `--rebuild` of the top build compiles nothing): 0 warnings. The 11 warnings are all in `SceneTests.hs` and `AnimationTests.hs`.
- Seen red: `mkWords` without the `reverse`, and without `nubOrd`, each fail both `mkWords` tests. `check-words.sh` rejects broken copies of the list, and `make-words.sh` with the LDNOOBW filter removed fails and leaves `words.txt` alone.
- Browser: the check script on the reviewer's build passed (`Words: 24031`, 285 spawned Words, one Kill typed). The first Enemy of the first Round took 1,493 ms against 588 and 543 ms in later Rounds, confirming the leftover delay above.
- Also for the author: `molest molests molested` are in the list (seen in the screenshot), and no filter lists them.
