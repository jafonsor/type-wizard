#!/usr/bin/env bash
# Check that the deployed build holds nothing of the Settings page, nor of the
# panel that shows it over the game and its button, and that the local build
# holds it all (docs/adr/0007), by the strings in each one's wasm. (The key shim
# and the style sheet, which both builds serve, name the panel's attributes and
# class and do nothing without them.)
#
#   tools/check-builds.sh DEPLOYED LOCAL
#
# DEPLOYED and LOCAL are the outputs of `nix build .#haskell-nix` and
# `nix build .#local`. Every failure is reported, and the exit status is then 1.
set -euo pipefail
export LC_ALL=C

[ $# -eq 2 ] || { echo "usage: tools/check-builds.sh DEPLOYED LOCAL" >&2; exit 2; }

failed=0
fail() { echo "check-builds: $*" >&2; failed=1; }

# The wasm of a build: in an Obelisk assets folder each name is a directory
# that holds the file (`immutable`) or names the one that does (`redirect`).
wasm() {
  local dir=$1/frontend.jsexe.assets/frontend.wasm
  [ -f "$dir/type" ] || { echo "check-builds: no wasm in $1" >&2; exit 1; }
  if [ "$(cat "$dir/type")" = redirect ]; then
    dir=$(dirname "$dir")/$(cat "$dir/target")
  fi
  echo "$dir/encodings/identity"
}

deployed=$(wasm "$1")
local_=$(wasm "$2")

holds() { grep -qaF -- "$2" "$1"; }

# The Settings page's button label is too common a word to look for; these are
# its own: its headline strings, a setting's description, and the local
# build's storage keys.
for s in \
  "Copy defaults file" \
  "All defaults" \
  "Reset all" \
  "setting-description" \
  "How long the Player is safe after a Hit" \
  "The colour of the squares of Enemies in Stages 1 to 3" \
  "Close settings" \
  "settings-panel" \
  "data-settings-panel" \
  "data-settings-toggle" \
  "typewizard.local.settings" \
  "typewizard.local.save"
do
  ! holds "$deployed" "$s" || fail "the deployed build holds \"$s\""
  holds "$local_" "$s" || fail "the local build lacks \"$s\""
done

# The published progress key is the deployed build's alone.
holds "$deployed" "typewizard.save" || fail "the deployed build lacks \"typewizard.save\""
! holds "$local_" "typewizard.save" || fail "the local build holds \"typewizard.save\""
# Neither reads what earlier builds stored as settings.
for w in "$deployed" "$local_"; do
  ! holds "$w" "typewizard.settings" || fail "$w holds \"typewizard.settings\""
done
# Both have "Reset progress", on the Start page, which also shows that the
# strings of a build can be found this way at all.
for w in "$deployed" "$local_"; do
  holds "$w" "Reset progress" || fail "$w lacks \"Reset progress\""
done

[ "$failed" -eq 0 ] && echo "check-builds: the deployed build is free of the Settings page, its panel and its button; the local build has them"
exit "$failed"
