#!/usr/bin/env bash
# Rebuild the committed word list, frontend/words/words.txt, and the SCOWL
# copyright text beside it, from pinned upstream revisions.
#
#   tools/make-words.sh
#
# Needs the network (to fetch the two upstream repositories), git, Python 3.7
# or newer with SQLite 3.33 or newer, and the sqlite3 command. The game build
# runs none of this: it embeds the committed file.
#
# The sources and filters are described in frontend/words/SOURCES.md. To add a
# word to the project's exclusions, edit frontend/words/exclude.txt and run
# this again.
set -euo pipefail
export LC_ALL=C

scowl_url=https://github.com/en-wl/wordlist.git
scowl_rev=1e5b7d3a72f47a71da5d28686c1dd4b397178485 # branch v2, 2026-06-24
ldnoobw_url=https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words.git
ldnoobw_rev=5faf2ba42d7b1c0977169ec3611df25a3c08eb13 # 2020-07-13

root=$(cd "$(dirname "$0")/.." && pwd)
words=$root/frontend/words

fail() { echo "make-words: $*" >&2; exit 1; }

for rev in "$scowl_rev" "$ldnoobw_rev"; do
  grep -q "$rev" "$words/SOURCES.md" || fail "SOURCES.md does not name revision $rev"
done

work=$(mktemp -d "${TMPDIR:-/tmp}/make-words.XXXXXX")
trap 'rm -rf "$work"' EXIT

# fetch URL REV DIR: check out exactly that commit.
fetch() {
  git init -q "$3"
  git -C "$3" fetch -q --depth 1 "$1" "$2"
  git -C "$3" -c core.autocrlf=false checkout -q --detach FETCH_HEAD
  [ "$(git -C "$3" rev-parse HEAD)" = "$2" ] || fail "$1 did not give $2"
}

echo "fetching SCOWL and LDNOOBW"
fetch "$scowl_url" "$scowl_rev" "$work/scowl"
fetch "$ldnoobw_url" "$ldnoobw_rev" "$work/ldnoobw"

# SCOWL's own tools, run from its checkout (they read data/ relative to it).
echo "building the SCOWL database"
db=$work/scowl.db
(cd "$work/scowl" && python3 -I combine.py create-db "$db") >"$work/create-db.log" 2>&1 ||
  { cat "$work/create-db.log" >&2; fail "SCOWL could not build its database"; }

# Size 35, American spelling, variant level 1 (the level of SCOWL's default
# dictionaries), no abbreviations, and no special categories (at this size the
# only one is the Roman numerals). The module is run as `python3 -m libscowl`
# would run it, which -I does not allow without adding the checkout to the path.
(cd "$work/scowl" && python3 -I -c '
import runpy, sys
sys.path.insert(0, ".")
runpy.run_module("libscowl", run_name="__main__")
' --db "$db" word-list 35 A 1 --wo-poses=abbr --categories=) \
  >"$work/scowl.txt" 2>"$work/word-list.log" ||
  { cat "$work/word-list.log" >&2; fail "SCOWL could not list the words"; }

# Only lowercase a-z, 3 to 14 letters. Capitalised entries (proper nouns) are
# dropped here, never lowercased.
grep -E '^[a-z]{3,14}$' "$work/scowl.txt" | sort -u >"$work/candidates"

# Every word SCOWL tags offensive or vulgar in any sense, at any size or
# spelling, with the inflected forms of that sense.
sqlite3 -batch -init /dev/null -noheader -list "$db" \
  "select distinct word from words join groups using (group_id)
    where usage_note glob 'offensive*' or usage_note glob 'vulgar*'" |
  sort -u >"$work/tagged"

tr -d '\r' <"$work/ldnoobw/en" | sort -u >"$work/ldnoobw.txt"

# An empty filter would silently filter nothing.
[ -s "$work/tagged" ] || fail "SCOWL gave no offensive or vulgar words"
[ -s "$work/ldnoobw.txt" ] || fail "the LDNOOBW list is empty"

# Remove whole words, then sort by length and alphabetically within a length.
sort -u "$work/tagged" "$work/ldnoobw.txt" "$words/exclude.txt" >"$work/banned"
comm -23 "$work/candidates" "$work/banned" |
  awk '{ print length($0), $0 }' | sort -k1,1n -k2,2 | cut -d' ' -f2 >"$work/words.txt"

"$root/tools/check-words.sh" \
  "$work/words.txt" "$words/exclude.txt" "$work/tagged" "$work/ldnoobw.txt"

cp "$work/words.txt" "$words/words.txt"
cp "$work/scowl/Copyright" "$words/Copyright"
echo "wrote $words/words.txt and $words/Copyright"
