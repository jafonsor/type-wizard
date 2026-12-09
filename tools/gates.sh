#!/usr/bin/env bash
# The gates: the pure tests of common, renderer and frontend (the page's deployed
# and local builds), and no warnings from our modules. Usage: gates.sh <name>
#
# It is tools/check.sh --test, so it builds in dist-newstyle/fast and reuses the
# .o files the agent's own check.sh runs left there: only what changed since is
# compiled, and the tests run at -O1 (about 15 s). The clean, hermetic builds
# (nix: both wasm builds, the Settings-page check on their output, the test
# checks again) run in the GitHub Action on each push to main, not here.
#
# Output goes to $GATES_OUT/<name> (default: $TMPDIR/type-wizard-gates).
# The last thing it does is write <out>/DONE, so a caller can wait on that file.
# On success DONE holds a fingerprint of the tree (`git diff HEAD`); a rerun with
# the same fingerprint would check the same thing.
set -u
cd "$(dirname "$0")/.."
out="${GATES_OUT:-${TMPDIR:-/tmp}/type-wizard-gates}/$1"
rm -rf "$out"; mkdir -p "$out"

tools/check.sh --test 2>&1 | tee "$out/check.log"
status=${PIPESTATUS[0]}
echo "gates exit=$status"
git status --short
if [ "$status" -eq 0 ]; then
  git diff HEAD | shasum | cut -d' ' -f1 >"$out/DONE"
else
  touch "$out/DONE"
fi
exit "$status"
