#!/bin/sh
# Start tools/dev.sh in the background and return when the page answers, or say
# why it will not. Run from the repo root through the cached shell:
#   direnv exec . tools/dev-up.sh <log-file> [timeout-s]      (port: JSADDLE_WARP_PORT, default 3003)
# Exit codes follow tools/wait-for.sh (0 up, 1 a compile error, 2 dev.sh died,
# 3 timed out), or 4 when the build is fine but the port does not answer.
# Ready means ghcid's log says "All good" and http://localhost:<port>/ answers;
# "swap published" is printed to ghcid's stdout and never reaches the log.
# Stop it with: pkill -f "tools/dev.sh"; pkill -f "ghcid.*dist-newstyle/dev"
log=${1:?usage: tools/dev-up.sh <log-file> [timeout-s]}
timeout=${2:-420}
port=${JSADDLE_WARP_PORT:-3003}
rm -f "$log"
nohup tools/dev.sh "$log" >"$log.out" 2>&1 &
pid=$!
tools/wait-for.sh "$timeout" "$pid" "$log" 'All good' 'error:|Failed,|rror: ' || { s=$?; tail -5 "$log.out" >&2; exit $s; }
for _ in 1 2 3 4 5 6 7 8 9 10; do
  curl -fs -o /dev/null "http://localhost:$port/" && { echo "dev-up: http://localhost:$port/ answers (pid $pid)"; exit 0; }
  sleep 1
done
echo "dev-up: build is fine but http://localhost:$port/ does not answer (pid $pid)" >&2
exit 4
