#!/bin/sh
# The hot reload dev build: the frontend run natively (-O0, interpreted) under
# ghcid and jsaddle-warp on http://localhost:$JSADDLE_WARP_PORT/ (default 3003).
# An edit reaches the open page in about 1 s with the game state kept (README
# "Hot reload dev build"). Run from the repo root through the cached shell:
#   direnv exec . tools/dev.sh <log-file>
# <log-file> gets ghcid's status ("All good" or the errors); the "swap published"
# lines go to ghcid's stdout, not here. tools/dev-up.sh starts this and waits. It builds in dist-newstyle/dev, so it runs beside
# ob-watch and ob-run. Start it once, in the background; stop it with
#   pkill -f "tools/dev.sh"; pkill -f "ghcid.*dist-newstyle/dev"
set -e
log=${1:?usage: tools/dev.sh <log-file>}
ghcid=$(command -v ghcid || true)
if [ -z "$ghcid" ]; then
  # ob-watch carries its own ghcid
  ghcid=$(grep -o '/nix/store/[a-z0-9]*-ghcid-[0-9.]*-bin/bin' "$(command -v ob-watch)" | head -1)/ghcid
fi
export JSADDLE_WARP_PORT=${JSADDLE_WARP_PORT:-3003}
exec "$ghcid" -c "cabal repl --constraint=\"frontend +hot-reload +local-settings\" lib:common lib:renderer lib:frontend exe:frontend-dev --builddir=dist-newstyle/dev -O0 --ghc-options=-O0 --ghc-options=-fno-specialise --ghc-options=-fno-expose-all-unfoldings --ghc-options=-fno-specialise-aggressively --ghc-options=-fno-late-specialise --ghc-options=-fno-cross-module-specialise" --test "Main.main" --no-height-limit --color=never -o "$log"
