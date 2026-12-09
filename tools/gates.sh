#!/usr/bin/env bash
# The gates (tests only) with a warning check. Usage: gates.sh <name> [extra flake packages...]
#
# Builds the targets, prints the test counts, then lists the warnings in our own
# modules. Nix writes a compile log whenever it builds a derivation locally, so
# the warnings come from `nix log`. Only a derivation with no log (substituted
# from a binary cache, or its log was collected) is rebuilt with --rebuild.
#
# Output goes to $GATES_OUT/<name> (default: $TMPDIR/type-wizard-gates).
# The last thing it does is write <out>/DONE, so a caller can wait on that file.
# On success DONE holds a fingerprint of the tree (`git diff HEAD`, which covers
# git add -N files); a rerun with the same fingerprint would check the same thing.
set -u
cd "$(dirname "$0")/.."
out="${GATES_OUT:-${TMPDIR:-/tmp}/type-wizard-gates}/$1"
rm -rf "$out"; mkdir -p "$out"

# A flake build sees only tracked files, so an untracked source file would be
# left out of the build and the gates could pass without it.
untracked=$(git ls-files --others --exclude-standard -- common frontend renderer backend static config tools)
if [ -n "$untracked" ]; then
  echo "untracked files the build does not see (run git add -N on them):"
  echo "$untracked"
  touch "$out/DONE"; exit 1
fi
sys=aarch64-darwin
# Tests only (no wasm, no optimised builds): the pure tests of common and renderer,
# and the page's two builds (frontend-test, and frontend-test-local with the
# Settings page). The wasm builds are not a gate: see README "Gates".
targets=(.#checks.$sys.common-test .#checks.$sys.renderer-test .#checks.$sys.frontend-test .#checks.$sys.frontend-test-local)

# Extra flake packages (such as a local build) as further arguments.
shift
targets+=("$@")

nix build "${targets[@]}" --cores 4 -L --accept-flake-config -o "$out/result" >"$out/build.log" 2>&1
echo "build exit=$?"
[ -e "$out/result" ] || { tail -40 "$out/build.log"; touch "$out/DONE"; exit 1; }
for c in common-test renderer-test frontend-test frontend-test-local; do
  echo -n "$c: "
  nix log ".#checks.$sys.$c" 2>/dev/null | tr '\r' '\n' | grep -E 'Cases:' | tail -1
done

# Our own packages only: the name right after the store hash, so the Obelisk
# libraries (obelisk-backend-lib-...) and other dependencies are left out.
drvs=$(nix-store -qR $(nix path-info --derivation "${targets[@]}") |
  grep -E -- '^/nix/store/[a-z0-9]{32}-(common|frontend|renderer|backend)-(lib|exe|test)-[^/]*\.drv$' | sort -u)
for d in $drvs; do
  name=$(basename "$d")
  log="$out/log-$name.log"
  if nix log "$d" >"$log" 2>/dev/null && [ -s "$log" ]; then
    echo "log      compiled=$(grep -c 'Compiling ' "$log") ${name#*-}"
  else
    nix build "$d^*" --rebuild --cores 4 -L >"$log" 2>&1
    echo "rebuild  exit=$? compiled=$(grep -c 'Compiling ' "$log") ${name#*-}"
  fi
done
echo "warnings in our modules:"
cat "$out"/log-*.log | tr '\r' '\n' | grep -E '\.hs:[0-9]+:[0-9]+.*warning' | sort | uniq -c
echo "(end of warnings)"
git status --short
# Fingerprint of the tree these gates ran on, so a later run can see that nothing changed.
git diff HEAD | shasum | cut -d' ' -f1 >"$out/DONE"
