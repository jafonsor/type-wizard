#!/bin/sh
# Wait for a file to say it worked, or failed, without waiting forever.
#   tools/wait-for.sh <timeout-s> <pid|-> <file> <ok-regex> [<fail-regex>]
# Polls every 2 s and stops on the first of:
#   0  the file matches <ok-regex>                (prints the matching line)
#   1  the file matches <fail-regex>              (prints the matching lines)
#   2  <pid> is no longer running (pass - for none)  (prints the file's tail)
#   3  <timeout-s> seconds passed                 (prints the file's tail)
# The fail regex is checked first, so an old success line cannot hide a new
# error. For a ghcid -o log the file is rewritten on each reload, so it holds
# the current state only.
timeout=${1:?usage: wait-for.sh <timeout-s> <pid|-> <file> <ok-regex> [<fail-regex>]}
pid=${2:?pid or -}
file=${3:?file}
ok=${4:?ok-regex}
fail=${5:-}
end=$(( $(date +%s) + timeout ))
while :; do
  if [ -n "$fail" ] && [ -f "$file" ] && grep -Eq "$fail" "$file"; then
    echo "wait-for: FAILED, $file matches /$fail/:" >&2
    grep -E "$fail" "$file" | head -20 >&2
    exit 1
  fi
  if [ -f "$file" ] && grep -Eq "$ok" "$file"; then
    echo "wait-for: ok, $(grep -E "$ok" "$file" | tail -1)"
    exit 0
  fi
  if [ "$pid" != "-" ] && ! kill -0 "$pid" 2>/dev/null; then
    echo "wait-for: process $pid ended before $file matched /$ok/; last lines:" >&2
    tail -15 "$file" 2>/dev/null >&2
    exit 2
  fi
  if [ "$(date +%s)" -ge "$end" ]; then
    echo "wait-for: gave up after ${timeout}s, $file never matched /$ok/; last lines:" >&2
    tail -15 "$file" 2>/dev/null >&2
    exit 3
  fi
  sleep 2
done
