#!/usr/bin/env bash
# Check a word list. Every failure is reported, and the exit status is then 1.
#
#   tools/check-words.sh [WORDS [EXCLUDE [BANNED...]]]
#
# WORDS defaults to frontend/words/words.txt and EXCLUDE to
# frontend/words/exclude.txt, so with no arguments this checks the committed
# list, with no network. Each further file lists words that must be absent too
# (make-words.sh passes SCOWL's tagged words and the LDNOOBW list; without
# them only a sample of those two filters is checked).
set -euo pipefail
export LC_ALL=C

root=$(cd "$(dirname "$0")/.." && pwd)
words=${1:-$root/frontend/words/words.txt}
exclude=${2:-$root/frontend/words/exclude.txt}
if [ $# -ge 2 ]; then shift 2; else shift $#; fi

failed=0
fail() { echo "check-words: $*" >&2; failed=1; }

# none MESSAGE LINES: fail, showing the first of them, unless LINES is empty.
none() {
  [ -z "$2" ] || fail "$1: $(printf '%s\n' "$2" | head -20 | tr '\n' ' ')"
}

for f in "$words" "$exclude" "$@"; do
  [ -s "$f" ] || { echo "check-words: $f is missing or empty" >&2; exit 1; }
done
[ "$(tail -c1 "$words" | wc -l)" -eq 1 ] || fail "no newline at the end of $words"

none "lines that are not [a-z]{3,14}" "$(grep -vnE '^[a-z]{3,14}$' "$words" || true)"
# A list cut short (at 8 letters, say) breaks no other rule.
none "lengths with no word" "$(awk '{ n[length($0)]++ } END { for (i = 3; i <= 14; i++) if (!n[i]) print i }' "$words")"
none "repeated words" "$(sort "$words" | uniq -d)"
awk '{ print length($0), $0 }' "$words" | sort -k1,1n -k2,2 | cut -d' ' -f2- |
  cmp -s - "$words" || fail "not sorted by length, then alphabetically"

# A mistyped exclusion (a capital, a space) would exclude nothing.
none "lines of $exclude that are not one lowercase word" "$(grep -vnE '^[a-z]+$' "$exclude" || true)"
for banned in "$exclude" "$@"; do
  none "words of $banned in the list" "$(comm -12 <(sort -u "$banned") <(sort -u "$words"))"
done

# Roman numerals: anything well formed as one, except the real words that
# happen to be. A new revision that adds such a word is added here.
roman='^m{0,3}(cm|cd|d?c{0,3})(xc|xl|l?x{0,3})(ix|iv|v?i{0,3})$'
real_roman='^(mix)$'
none "Roman numerals" "$(grep -E "$roman" "$words" | grep -vE "$real_roman" || true)"

# present WORD... and absent WORD...: samples that show each filter at work.
present() {
  for w; do grep -qx "$w" "$words" || fail "'$w' is missing: $why"; done
}
absent() {
  for w; do ! grep -qx "$w" "$words" || fail "'$w' is present: $why"; done
}
why="real words spelt with Roman numeral letters must survive"
present mix civic civil mimic vivid
why="Roman numerals"
absent xci xcix xiv
why="US spelling"
present color center theater gray organization neighborhood
absent colour centre theatre grey organisation neighbourhood
why="plurals and verb forms"
present dogs walked walking dictionaries understandings
why="proper nouns"
absent london monday paris wednesday christmas protestants christianity
why="abbreviations"
absent rpm
why="SCOWL's offensive and vulgar tags"
absent bugger buggers
why="the LDNOOBW list"
absent sex nude undressing domination pornography masturbation
why="the project's offensive-looking Words of 9 to 14 letters, and their other forms"
absent bloodying damnation damnedest ejaculations incestuous pornographic escorting snatching suckering
absent copulation prostitution promiscuous titillating molesting testicles virginity obscenity vulgarity
absent defecating excrement castrated circumcision menstruation nincompoop imbeciles cretinous crippling
absent degenerate genocides holocaust beheading strangled suffocation behead molested cretin jackass
absent sluts whores bastards bitched bitching rapists raped penises vaginal anuses rectums
why="neutral Words about sex or identity stay"
present homosexual homosexuals homosexuality homophobic bisexuals heterosexual heterosexuals hermaphrodite

[ "$failed" -eq 0 ] || exit 1
echo "check-words: $words passes, $(wc -l <"$words" | tr -d ' ') words"
awk '{ n[length($0)]++ } END { for (i = 3; i <= 14; i++) printf "  %d letters: %d\n", i, n[i] }' "$words"
