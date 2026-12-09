#!/usr/bin/env bash
# Fast native check: builds common, renderer and frontend at -O0 in a build
# directory of its own (dist-newstyle/fast). With --test it also runs the pure
# tests (common-test takes about 30 s to run, so it is opt-in).
#
# It covers the native side only. Code compiled out natively (the wasm FFI,
# frontend/wasm) and the optimised wasm build are checked by tools/gates.sh.
#
# Warnings: cabal prints a module's warnings only when it compiles that module,
# so this script keeps them in dist-newstyle/fast/warnings.txt and reports them
# on every run until the file that has them is edited.
#
# Runs in the dev shell: the direnv one when it is loaded (IN_NIX_SHELL set),
# otherwise through `nix develop`, which costs about 45 s per call. Run
# `.direnv/bin/nix-direnv-reload` once to build the direnv shell cache.
set -u
cd "$(dirname "$0")/.."

if [ -z "${IN_NIX_SHELL:-}" ]; then
  # A caller's shell (an agent's, a script's) has not loaded direnv, so load it here.
  if command -v direnv >/dev/null && compgen -G ".direnv/flake-profile-*" >/dev/null; then
    exec direnv exec . "$0" "$@"
  fi
  exec nix develop --accept-flake-config --option builders '' -c "$0" "$@"
fi

B=dist-newstyle/fast
mkdir -p "$B"
W="$B/warnings.txt"
log=$(mktemp)
status=0
run() { "$@" >>"$log" 2>&1 || { status=1; tr '\r' '\n' <"$log" | tail -40; return 1; }; }

run cabal build lib:common lib:renderer lib:frontend --builddir="$B" --ghc-options=-O0 -j4
if [ "${1:-}" = "--test" ] && [ $status -eq 0 ]; then
  run cabal test common renderer frontend --builddir="$B" --ghc-options=-O0 -j4
  # The page's other build, with the Settings page (ADR 0007).
  run cabal test frontend --flags=local-settings --builddir="$B-local" --ghc-options=-O0 -j4
fi

# cabal rewrites this tracked file on every build; README: never commit it.
git diff --quiet -- static/generated/src/Obelisk/Generated/Static.hs ||
  git checkout -- static/generated/src/Obelisk/Generated/Static.hs

# Warnings from this run, plus earlier ones whose file has not been edited since.
fresh=$(tr '\r' '\n' <"$log" | grep -E '^[^ ]+\.hs:[0-9]+:[0-9]+.*warning' | sort -u)
kept=""
if [ -f "$W" ]; then
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    f=${line%%:*}
    for p in common renderer frontend; do
      [ -e "$p/$f" ] && [ "$p/$f" -ot "$W" ] && kept+="$line"$'\n'
    done
  done <"$W"
fi
all=$(printf '%s\n%s\n' "$fresh" "$kept" | grep -v '^$' | sort -u)
printf '%s\n' "$all" | grep -v '^$' >"$W" || : >"$W"
[ -z "$all" ] || { echo "warnings:"; echo "$all"; status=1; }

tr '\r' '\n' <"$log" | grep -E 'Cases:' | tail -2
rm -f "$log"
exit $status
