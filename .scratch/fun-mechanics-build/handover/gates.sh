#!/usr/bin/env bash
# README gates with a forced warning check. Usage: gates.sh <name>
set -u
cd /Users/joaorodrigues/devs/type-wizard
out=/private/tmp/claude-501/-Users-joaorodrigues-devs-type-wizard/fa73be15-fb8a-4cc0-b39a-7dd15455c711/scratchpad/gates/$1
rm -rf "$out"; mkdir -p "$out"
sys=aarch64-darwin
targets=(.#haskell-nix .#local .#checks.$sys.common-test .#checks.$sys.renderer-test)

# Extra flake packages (such as a local build) as further arguments.
shift
targets+=("$@")

nix build "${targets[@]}" --cores 4 -L --accept-flake-config -o "$out/result" >"$out/build.log" 2>&1
echo "build exit=$?"
[ -e "$out/result" ] || { tail -40 "$out/build.log"; exit 1; }
for c in common-test renderer-test; do
  echo -n "$c: "
  nix log ".#checks.$sys.$c" 2>/dev/null | tr '\r' '\n' | grep -E 'Cases:' | tail -1
done

drvs=$(nix-store -qR $(nix path-info --derivation "${targets[@]}") |
  grep -E -- '-(common|frontend|renderer|backend)-(lib|exe|test)-[^/]*\.drv$' | sort -u)
for d in $drvs; do
  log="$out/rebuild-$(basename "$d").log"
  nix build "$d^*" --rebuild --cores 4 -L >"$log" 2>&1
  code=$?
  echo "rebuild exit=$code compiled=$(grep -c 'Compiling ' "$log") $(basename "$d" | cut -d- -f2-)"
  [ $code -eq 0 ] || grep -E 'error:|deterministic' "$log" | head -5
done
echo "warnings in our modules:"
cat "$out"/*.log | grep -E '\.hs:[0-9]+:[0-9]+.*warning' | sort | uniq -c
echo "(end of warnings)"
git status --short
