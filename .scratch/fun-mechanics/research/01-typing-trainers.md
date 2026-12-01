# Typing trainers and consistency

Research for [01-research-typing-trainers](../issues/01-research-typing-trainers.md), done 2026-11-28.

Method: tool behaviour comes from reading source or first-party docs, not from running the hosted apps, so a deployed version may differ. Bracketed keys such as [MT-stats] are listed under [Sources](#sources). "My inference" marks a conclusion no source states. "Not verified" marks a gap.

## Short answers

1. **Consistency.** There is no shared definition. Monkeytype maps the coefficient of variation (CoV) of per-second raw words per minute (wpm) to 0-100 over the whole test, counting spaces and wrong letters. Klavaro's "fluidity" is `100 × (1 − CoV)` of per-keystroke speed over correct keystrokes only. Amphetype's "viscosity" is the squared CoV of per-character times, with correction time included. I found no consistency measure in keybr.
2. **Target pace.** Monkeytype has a constant-speed pace caret, optional live wpm, and pass/fail floors on speed, accuracy and single-word speed (all off by default). keybr has no pace caret that I found: a target speed colours each letter and gates new letters. Other trainers gate progress after an exercise, mostly on accuracy or speed.
3. **Weak keys.** keybr ranks single letters by smoothed time per correct press and puts the weakest in every word. Monkeytype's `weakspot` ranks letters by time plus an error penalty and picks the highest-scoring of 20 random words. Amphetype ranks keys, trigrams and words and builds drills from them. Klavaro ranks characters by errors and by time. I found no examined tool that measures a player's weak two-letter pairs and chooses text from them.
4. **Research.** The evidence is old, correlational or small. Best supported: short spread-out sessions beat long ones; skilled typists are more consistent and faster typists tend to err less (correlations); wanting to type faster is associated with speed in one study but not another. A classroom experiment found no gain in final speed or accuracy from external pacing. A typewriter-era research synthesis argues against metronomic rhythm drills and for separate speed and accuracy practice with goals slightly above the current rate. I found no controlled study showing that adaptive weak-key practice, pace carets or consistency rewards work.

## 1. Defining and measuring consistency

| Tool | Samples | Formula | Window | Spaces | Errors |
| --- | --- | --- | --- | --- | --- |
| Monkeytype `consistency` | raw wpm of each 1 s bucket | `100 × (1 − tanh(c + c³/3 + c⁵/5))` | whole test | counted | wrong letters counted |
| Monkeytype `keyConsistency` | time between key presses | same | whole test | counted | wrong presses counted; Backspace not |
| Monkeytype `wpmConsistency` | running-average wpm at each second | same | whole test | in correct words | only correct text counts |
| Klavaro fluidity | `sqrt(1/dt)` per correct keystroke | `max(2, 100 × (1 − s/mean))` | one exercise | counted | wrong keys and corrections excluded |
| Amphetype viscosity (original typing widget) | time per character | `mean(((t − mean)/mean)²)`, lower is better | one text, trigram or word | counted | time lost to errors included |

`c` is standard deviation divided by mean.

### Monkeytype

- All three scores go through one function: `kogasa(stdDev / mean)`, rounded to two decimals, with 0 if not a number. The standard deviation is the population one. [MT-stats] [MT-numbers]
- The headline score samples "burst" wpm: the number of inserted characters in each 1-second bucket, as `chars / 5 / minutes`. A final partial bucket of at least half a second is added in tests not limited by time. It is momentary, not a running average. [MT-stats] [MT-wpm]
- Every inserted character counts, so spaces and wrong letters count, including letters that "stop on error" rejects (they are still logged). Deletions do not. A second with no typing is a zero sample. [MT-stats] [MT-insert]
- `keyConsistency` uses the intervals between successive key presses, dropping the last interval. The tracked keys include letters, digits, punctuation, Space, Enter and Tab, not Backspace or Shift. Held-key repeats are ignored. [MT-stats] [MT-keys] [MT-keydown]
- The About page describes consistency as based on the variance of raw wpm, via the CoV, mapped to 0-100. [MT-about]
- My arithmetic: for ordinary values the mapping is close to `100 × (1 − c)` (c = 0.2 gives about 80, c = 0.5 about 50), but it never goes below 0.

### Klavaro 3.14

- Each correct keystroke records the time `dt` since the previous recorded mark, spaces included. The sample is `sqrt(1/dt)`. The first two entries are skipped, `s` is the sample standard deviation, and the result has a floor of 2. [KL-tutor]
- A wrong key resets the timing mark and records no sample. In the fluidity exercise, Backspace also resets it. So mistakes and corrections do not enter the score directly. [KL-tutor]
- Default goals for that exercise are 97% accuracy, 50 wpm and 70% fluidity. The closing comment checks accuracy first, then speed, then rhythm. [KL-tutor] [KL-fluid]

### Amphetype

- The original typing widget computes wpm as `12 / mean seconds per character` and viscosity as above. A character's time runs from when the text was first correct up to the previous character to when it is first correct up to this one, so error and correction time is included. [AM-quizzer]
- The same measure is computed locally for each trigram and word of more than three characters, against that span's own mean, and stored as a median over occurrences. [AM-quizzer]
- A newer widget, labelled beta, instead sums the squared time above the median, so only slower-than-median keystrokes add viscosity. [AM-timing] [AM-changelog]

## 2. Showing and rewarding a target pace

### Monkeytype

- **Pace caret** (off by default): a second caret moving at a constant speed set from a personal best (overall or per tag), the last test, the average of the last 10, the best of the last 24 hours, or a custom wpm. It advances one character every `60 / (wpm × 5)` seconds, spaces included. [MT-pace] [MT-config] [MT-defaults]
- Outside blind mode, submitting a wrong word moves the pace caret ahead by that word's length (with its space); correcting the word later takes the shift back. [MT-pace] [MT-wordnav]
- **Live speed** (off by default): wpm over the whole test so far, counting correct words, refreshed each second (raw wpm in blind mode). A separate live "burst" shows the last word's speed. [MT-live] [MT-timer] [MT-defaults]
- **Minimum speed**: the test fails if that running wpm drops below the threshold, checked each second once past the fourth word. **Minimum accuracy** fails it when running accuracy drops below its threshold, with no word condition. [MT-timer]
- **Minimum word burst**: the test fails when one word is typed below the threshold. "Flex" lowers it for longer words: `min(s, floor(s × 1.03^(−2 × (length − 3))))`. [MT-fail] [MT-whorf]
- These floors only punish. I saw no bonus for holding a pace.

### keybr

- The player sets a target speed (default 175 characters per minute, which is 35 wpm; range 75-750). Each letter's confidence is `target time per key / measured time per key`; 1 or more means on target. [KB-settings] [KB-target]
- Letters are coloured by confidence, red to green. A new letter unlocks when the included letters reach the target. [KB-help] [KB-targettext] [KB-guided]
- After each lesson it shows speed, accuracy and a score with the difference from the player's average [KB-gauges]. The score is `speed × distinct characters / (errors + 1) × length / 50` [KB-result].
- Other feedback: runs of consecutive lessons at 100%, 97% and 95% accuracy [KB-streaks], a daily practice-time goal [KB-daily], and a forecast of lessons left until a letter reaches the target, shown only when the fitted trend has R² of at least 0.5 [KB-rate].
- The separate typing test page shows speed so far during typing [KB-testspeed]. I found no pace caret or live speed in the practice screen's indicators.

### Gates after an exercise

- GNU Typist re-runs a drill whose error rate exceeds the maximum, 3% by default (practice-only drills excepted). [GT]
- Amphetype repeats a text typed below a minimum wpm or accuracy. Defaults are 0 for both, except 97% accuracy for generated lessons. [AM-quizzer] [AM-config]
- ngram-type does not advance until the lesson meets the minimum wpm and accuracy. [NG]

## 3. Finding weak keys and choosing practice text

### keybr (guided lessons)

- **Measure.** For each key in a lesson, the mean time of presses that had no error. Presses with an error are counted but left out of the time. Time is divided by one plus the number of modifier or dead keys held, and key means outside 40-12000 ms are discarded. [KB-histogram] [KB-ttt]
- **Smoothing.** Exponential smoothing across lessons with weight 0.1 on the newest; the best smoothed value is also kept. [KB-keystats] [KB-filter]
- **Selection.** At least six letters, added in frequency order (or keyboard order by option). By default a new letter unlocks once every included letter has *ever* reached the target. [KB-guided]
- **Focus.** The included letter with the lowest confidence below 1 (unmeasured counts as 0). By default this uses best-ever confidence, so a letter that reached the target and then decayed is not picked again; the "recover keys" option uses current confidence for both unlocking and focus. [KB-guided] [KB-settings]
- **Errors do not steer selection.** Miss counts are stored and charted, but confidence uses time only. [KB-target] [KB-histogram]
- **Text.** Every word uses only included letters and contains the focus letter. Real dictionary words are used by default, topped up with phonetically generated pseudo-words when fewer than 15 match. A lesson is about 100-200 characters. [KB-guided] [KB-dictionary] [KB-fragment]

### Monkeytype

- **`weakspot` mode** ("Focus on slow and mistyped letters"). Each keystroke scores the milliseconds since the previous input, plus 5000 if wrong. Each character keeps a mean that becomes a moving average after 50 samples. A word scores the mean over its characters that have data; the highest of 20 random words is chosen. [MT-weak] [MT-funbox]
- The score is stored under the character that was **typed**, not the one expected, so a mistake raises the weight of the wrongly pressed letter [MT-insert] [MT-weak]. My inference: this is unintended or at least a poor target.
- The scores live in a module variable and I saw no saving, so they last only for the page session. [MT-weak]
- **Practise words** (after a test): missed words, repeated as often as they were missed; missed words with the word before them; or the slowest words by burst (up to 20% of those typed), the slowest repeated most. At most 20 items, or 10 for pairs or combined lists. [MT-practise]

### Amphetype

- Records median time, errors and viscosity for each **key, trigram and word**. [AM-quizzer]
- The analysis tab ranks them as slowest, least fluid, least accurate, most mistyped, most common or "most damaging" (`count × time² × (1 + misses/count)`), with a minimum-count filter. [AM-stats]
- The chosen items go to a lesson generator: by default 3 copies, in groups of 2, optionally padded with up to 10 words containing them. [AM-lesson] [AM-config]
- Optional auto-review (off by default) drills every mistyped word from the last text plus the slowest quarter of the rest. [AM-quizzer] [AM-config]

### Klavaro and ngram-type

- Klavaro keeps, per character, an error count (one error is forgiven after roughly every 11 correct presses) and recent press times. It offers a special drill at 60 accumulated errors, or, once 40 characters have timings, when the 10th slowest is more than 2.2 times slower than the 40th. The drill is pseudo-words whose letters are drawn in proportion to errors or time. [KL-accur] [KL-adapt]
- ngram-type drills lists of common n-grams chosen by the user, with settings for scope, combination and repetition. Its README describes no adaptation to measured weaknesses. [NG]

## 4. What research says

### Consistency and speed (correlational)

- In two studies of typists from 17 to 104 net wpm, skill was related to the consistency of timing for the same keystroke, to overlapping successive keystrokes, and to how far ahead the typist reads. Abstract only. [Salthouse1984]
- In 168,000 online volunteers (mean 52 wpm), wpm correlated with rollover (pressing a key before releasing the last, r = 0.73), fewer error corrections (r = −0.36) and fewer uncorrected errors (r = −0.21). Self-selected, observational. [Dhakal2018]
- Caution: the same paper's "standard deviation" of 11 ms for fast against over 120 ms for slow typists is spread **between people** in each group, not one typist's rhythm. [Dhakal2018, Table 3]
- None of this shows that practising evenness makes anyone faster.

### Pacing

- **One experiment.** High-school typing classes, 120 students per condition, a mean of about 50 five-minute trials over four weeks. "Externally paced" students had to hit marks called every 15 seconds, neither ahead nor behind; the others only had an end goal. Both used individual speed goals. Final speed and errors did not differ significantly. The paced group appeared to reach practice goals sooner (means for one skill level; I found no significance test). Reactions ran from enjoyment to annoyance and nervousness. The author reports many broken practice rules and fatigue from massed practice, which weakens the null result. [West1968]
- **Synthesis.** West's reviews advise teacher-paced keystrokes only briefly at the very start; call rhythm drills with equal intervals useless for accuracy, because efficient rhythm is not metronomic and emerges from typing at the right speed [West1962, pp. 6, 13-15] [West1974, pp. 5, 15]. The 1974 edition says outcomes of external pacing vary with the surrounding rules and recommends a mix of paced and self-paced practice [West1974, p. 12].

### Speed against accuracy

- West reports many studies finding essentially no correlation between students' speed and errors, and infers that the two need separate practice. He finds early emphasis on speed at least as good as early emphasis on accuracy, and mostly better. [West1962, pp. 8, 11] [West1974, p. 11]
- His recommended cycle: practise 1-2 wpm steps above the current rate regardless of errors until about 5 wpm is gained, then drop 2 wpm and practise back up with at most 2 errors a minute. He states that no study had tested the programme as a whole. [West1974, pp. 13, 16-17]
- He also holds that accuracy depends mainly on typing at the right rate, slightly below the one where errors become excessive. [West1974, p. 15]
- My observation: West's zero correlation differs from Dhakal's negative ones; the populations and error measures differ.
- Skilled typists told to favour speed or accuracy can trade one for the other, mostly through keystroke-level processing, but could not go faster than about 100 ms per keystroke. This concerns control in the moment, not learning. Abstract only. [Yamaguchi2013]
- I found no controlled evidence that "accuracy first" practice produces faster learning, although several tools gate on accuracy.

### Targeted practice

- 60 university students: performance was best among those who had taken a typing class **and** reported a goal of typing fast in everyday use. Retrospective self-report, no causal direction. The authors cite older work (not read here) recommending 10-15 minutes a day above comfortable speed, then work on the difficulties it exposes. [Keith2007]
- 1,301 students: reported deliberate practice (having tried to improve, mostly speed) did **not** differ between the most and least proficient groups, while time spent typing, years of use, fingers used and not looking at the keyboard did. Also correlational. [Pinet2022]
- Skilled typists practising a set of words typed trained words fastest, then new words from trained letters, then words from untrained letters. A short laboratory effect; on a normal keyboard the advantage for bigrams with trained letters was about 5 ms. [Crump2010]
- West: practise ordinary language over a wide vocabulary, because skill sits largely in 2-3 letter sequences and gains transfer mainly to the sequences practised. He found special drills, error-analysis charts and retyping mistyped words no better than ordinary practice for accuracy. He does propose contrast drills for commonly confused neighbouring keys, as an argument from principle that he says had not been tried. [West1962, pp. 3-5, 11, 13] [West1974, pp. 14-16]
- I found no controlled comparison of adaptive weak-key selection (keybr, Monkeytype, Amphetype) with ordinary practice. keybr's example learner profiles are selected anecdotes. [KB-help]

### Schedule and incentives

- Postal workers learning to type: one 1-hour session a day was most efficient per hour and two 2-hour sessions a day least, including on retention. Speed fell about 30% in retention tests up to nine months later. Judged by trainees' ratings alone, the schedule with the slowest learning, lowest accuracy and poorest retention would have been recommended. The best schedule also took the most calendar weeks. [Baddeley1978]
- The authors argue that people drift to whichever typing method pays off immediately. With 22 students, a mild immediate penalty for not watching the screen (which falls on looking at the keys) improved uptake and retention of touch typing. [Yechiam2003]

## Notes for the dependent tickets (all my inference)

**Rewarding a steady pace**

- A per-second measure like Monkeytype's assumes continuous text. In Type Wizard, pauses with no Word to type, choosing the next Enemy and Lock would all read as unevenness. Intervals between Keystrokes within one Word are a cleaner sample.
- Decide what a Typo does to the measure. Excluding it (Klavaro) lets sloppy typing score as steady, which the map forbids, so an accuracy condition would be needed alongside.
- Evidence favours individual goals slightly above the current rate over rewarding metronomic evenness. "Hold at least this wpm accurately" has more support than "keep intervals equal", though neither is proven in a game.

**Weak-key training**

- Charge a Typo to the expected letter, and keep Typo-affected intervals out of timing.
- Leave each Word's first letter out of timing, or treat it separately: it includes finding a target.
- Keep a smoothed value per letter (or pair) with a minimum sample count, and judge current rather than best-ever performance.
- Weight the choice among ordinary Words instead of making drills. The Available Letter rule already limits first letters.
- Letter pairs match the research's unit of skill better than single letters, but need far more data.

## Not verified

- TypeRacer, 10fastfingers, Nitro Type, ZType, TypingClub and Typing.com were not examined.
- The individual studies behind West's reviews (mostly via his 1969 book) were not read. All West evidence concerns classroom typewriting. The ERIC scans are OCR text, and page numbers are the printed ones as read from it.
- Dvorak et al. (1936) and Book (1925) were not read. Salthouse (1984) and Yamaguchi et al. (2013) were read as abstracts only.
- "I found no ..." statements reflect a limited search, not a systematic review.

## Sources

Monkeytype, commit `374121e`. Paths are under `https://github.com/monkeytypegame/monkeytype/blob/374121eb754a52690b9ebb2814e5fe736ae5e2cc/`; TypeScript paths below start at `frontend/src/ts/`.

- [MT-stats] `test/engine/events/stats.ts` (`consistencyOf`, `getBurstHistory`, `getWpmHistory`, `getKeypressSpacing`, `getResultStats`)
- [MT-numbers] `packages/util/src/numbers.ts` (`stdDev`, `kogasa`)
- [MT-wpm] `utils/numbers.ts` (`calculateWpm`)
- [MT-insert] `input/handlers/insert-text.ts`
- [MT-keys] `input/helpers/test-event-code.ts`
- [MT-keydown] `input/handlers/keydown.ts`
- [MT-about] `components/pages/AboutPage.tsx`
- [MT-pace] `test/pace-caret.ts`
- [MT-wordnav] `input/helpers/word-navigation.ts`
- [MT-config] `config/metadata.tsx`
- [MT-defaults] `constants/default-config.ts`
- [MT-live] `states/live-stats.ts`
- [MT-timer] `test/engine/test-timer.ts` (`checkIfFailed`, `timerStep`)
- [MT-fail] `input/helpers/fail-or-finish.ts`
- [MT-whorf] `utils/misc.ts` (`whorf`)
- [MT-weak] `test/weak-spot.ts`
- [MT-funbox] `packages/funbox/src/list.ts`
- [MT-practise] `test/practise-words.ts`

keybr, commit `05a37bc`. Paths are under `https://github.com/aradzie/keybr.com/blob/05a37bc5265f65ff538c59c613db29442f345d51/packages/`.

- [KB-guided] `keybr-lesson/lib/guided.ts`
- [KB-target] `keybr-lesson/lib/target.ts`
- [KB-settings] `keybr-lesson/lib/settings.ts`
- [KB-dictionary] `keybr-lesson/lib/dictionary.ts`
- [KB-fragment] `keybr-lesson/lib/text/fragment.ts`
- [KB-daily] `keybr-lesson/lib/dailygoal.ts`
- [KB-rate] `keybr-lesson/lib/learningrate.ts`
- [KB-keystats] `keybr-result/lib/keystats.ts`
- [KB-result] `keybr-result/lib/result.ts`
- [KB-streaks] `keybr-result/lib/accuracy.ts`
- [KB-histogram] `keybr-textinput/lib/histogram.ts`
- [KB-ttt] `keybr-textinput-events/lib/timetotype.ts`
- [KB-filter] `keybr-math/lib/filter.ts`
- [KB-gauges] `keybr-lesson-ui/lib/gauges.tsx`
- [KB-targettext] `page-practice/lib/settings/lesson/TargetSpeedProp.tsx`
- [KB-help] `page-help/lib/HelpPage.tsx`
- [KB-testspeed] `page-typing-test/lib/session/duration.ts` and `page-typing-test/lib/components/TestProgress.tsx`

Amphetype, commit `ae8a31b`. Paths are under `https://gitlab.com/franksh/amphetype/-/blob/ae8a31bb6bf61d4c262ee3af40f45bc5a025b695/`.

- [AM-quizzer] `amphetype/Quizzer.py`
- [AM-timing] `amphetype/timingtuple.py`
- [AM-changelog] `CHANGELOG.md`
- [AM-stats] `amphetype/StatWidgets.py`
- [AM-lesson] `amphetype/Lesson.py`
- [AM-config] `amphetype/Config.py`

Klavaro 3.14 source archive: https://downloads.sourceforge.net/project/klavaro/klavaro-3.14.tar.bz2

- [KL-tutor] `src/tutor.c` (`tutor_calc_stats`, `tutor_eval_forward`, `tutor_eval_forward_backward`, `tutor_init_goals`)
- [KL-fluid] `src/fluidness.c` (`fluid_comment`)
- [KL-accur] `src/accuracy.c`, `src/accuracy.h`
- [KL-adapt] `src/adaptability.c`

Other tools:

- [GT] GNU Typist manual: https://www.gnu.org/software/gtypist/doc/gtypist.html
- [NG] ngram-type README: https://github.com/ranelpadon/ngram-type

Research:

- [Salthouse1984] Salthouse, "Effects of age and skill in typing", J. Exp. Psychol. General 113(3): https://pubmed.ncbi.nlm.nih.gov/6237168/
- [Dhakal2018] Dhakal, Feit, Kristensson, Oulasvirta, "Observations on typing from 136 million keystrokes", CHI 2018: https://www.pokristensson.com/pubs/DhakalEtAlCHI2018.pdf
- [West1962] West, "Implications of research for teaching typewriting", Delta Pi Epsilon Research Bulletin 2: https://files.eric.ed.gov/fulltext/ED018630.pdf
- [West1968] West, "Effects of interval pacing on the acquisition of typewriting skill", final report, City University of New York: https://files.eric.ed.gov/fulltext/ED019510.pdf
- [West1974] West, "Implications of research for teaching typewriting", second edition: https://files.eric.ed.gov/fulltext/ED107884.pdf
- [Yamaguchi2013] Yamaguchi, Crump, Logan, "Speed-accuracy trade-off in skilled typewriting", J. Exp. Psychol. HPP 39(3): https://pubmed.ncbi.nlm.nih.gov/23127474/
- [Keith2007] Keith, Ericsson, "A deliberate practice account of typing proficiency in everyday typists", J. Exp. Psychol. Applied 13(3), preprint: https://www.humanw.tu-darmstadt.de/media/orgpsy/keithericsson2007_preprint.pdf
- [Pinet2022] Pinet, Zielinski, Alario, Longcamp, "Typing expertise in a large student population", Cognitive Research 7:77: https://link.springer.com/content/pdf/10.1186/s41235-022-00424-3.pdf
- [Crump2010] Crump, Logan, "Episodic contributions to sequential control: learning from a typist's touch", J. Exp. Psychol. HPP 36(3): https://www.crumplab.com/publications/Crump/files/3903/Crump%20and%20Logan%20-%202010%20-%20Episodic%20contributions%20to%20sequential%20control%20Lear.pdf
- [Baddeley1978] Baddeley, Longman, "The influence of length and frequency of training session on the rate of learning to type", Ergonomics 21(8): https://www.gwern.net/doc/psychology/spaced-repetition/1978-baddeley.pdf
- [Yechiam2003] Yechiam, Erev, Yehene, Gopher, "Melioration and the transition from touch-typing training to everyday use", Human Factors 45(4): https://yeldad.net.technion.ac.il/files/2016/12/type.pdf
