#!/usr/bin/env bash
# Mutation check: apply each mutant to the source, run the pure tests of
# `common`, and report whether a test went red (KILLED) or none did (SURVIVED).
# A mutant that does not compile is BUILD-ERROR: it proves nothing, fix it.
#
# usage: tools/mutate.sh <mutants-file> [name]
#
# Mutants file, one block per mutant (old and new may span lines):
#
#   @@ M1 matching ignores case
#   common/src/Game/State/Typing.hs
#   <<<<
#   matches e = firstChar e == Just c
#   ====
#   matches e = fmap toLower (firstChar e) == Just (toLower c)
#   >>>>
#
# `old` must occur exactly once in the file. Each file is restored from a copy
# taken before the edit (never `git checkout`: the tree may hold uncommitted
# work), also on Ctrl-C. The baseline (no mutant) must be green first.
#
# Builds only common-test, at -O1, in the build directory of tools/check.sh
# (dist-newstyle/fast), so a run after `check.sh --test` starts warm. It edits
# the working tree: do not run it beside gates, another build or an editing
# agent. Writes $MUTATE_OUT/<name>/results.txt and, last, DONE there (default
# $TMPDIR/type-wizard-mutate). Run it with run_in_background and wait for DONE.
set -u
cd "$(dirname "$0")/.."
[ $# -ge 1 ] && [ -f "$1" ] || { sed -n '2,/^set -u/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 2; }

if [ -z "${IN_NIX_SHELL:-}" ]; then
  if command -v direnv >/dev/null && compgen -G ".direnv/flake-profile-*" >/dev/null; then
    exec direnv exec . "$0" "$@"
  fi
  exec nix develop --accept-flake-config --option builders '' -c "$0" "$@"
fi

export MUTANTS_FILE="$1"
export OUT="${MUTATE_OUT:-${TMPDIR:-/tmp}/type-wizard-mutate}/${2:-run}"
export BUILDDIR=dist-newstyle/fast
rm -rf "$OUT"; mkdir -p "$OUT"

exec python3 -I - <<'PY'
import os, re, shutil, signal, subprocess, sys

mutants_file, out, builddir = os.environ["MUTANTS_FILE"], os.environ["OUT"], os.environ["BUILDDIR"]
results = os.path.join(out, "results.txt")
backups = {}  # path -> original text, restored on exit

def restore():
    for p, s in backups.items():
        open(p, "w").write(s)
    backups.clear()

def bail(*_):
    restore()
    sys.exit(130)
signal.signal(signal.SIGINT, bail)
signal.signal(signal.SIGTERM, bail)

def parse(text):
    ms = []
    for block in re.split(r"(?m)^@@ ", text)[1:]:
        head, _, rest = block.partition("\n")
        path, _, rest = rest.partition("\n")
        m = re.fullmatch(r"<<<<\n(.*?)\n====\n(.*?)\n?>>>>\n?", rest, re.S)
        if not m:
            sys.exit("bad block for mutant: " + head)
        ms.append((head.strip(), path.strip(), m.group(1), m.group(2)))
    return ms

def run(cmd, cwd=None):
    r = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return r.returncode, r.stdout.decode(errors="replace").replace("\r", "\n")

def test():
    """Returns (status, detail): GREEN, RED (failing test names) or BUILD-ERROR."""
    rc, log = run(["cabal", "build", "common:test:common-test", "--builddir=" + builddir,
                   "--ghc-options=-O1", "-j4"])
    if rc != 0:
        errs = [l for l in log.splitlines() if re.search(r"\.hs:\d+:\d+.*error", l)]
        return "BUILD-ERROR", "; ".join(errs[:3]) or log[-300:]
    rc, binpath = run(["cabal", "list-bin", "common:test:common-test", "--builddir=" + builddir,
                       "--ghc-options=-O1"])
    rc, log = run([os.path.abspath(binpath.strip().splitlines()[-1])], cwd="common")
    if rc == 0:
        return "GREEN", ""
    names = [l[4:].strip() for l in log.splitlines() if l.startswith("### ")]
    if not names:
        return "RED", log[-300:]
    return "RED", "; ".join(names[:4]) + (" ..." if len(names) > 4 else "")

lines = []
def report(s):
    print(s, flush=True)
    lines.append(s)
    open(results, "w").write("\n".join(lines) + "\n")

status, detail = test()
if status != "GREEN":
    report("BASELINE %s %s" % (status, detail))
    report("Baseline is not green: fix the tests before mutating.")
    open(os.path.join(out, "DONE"), "w").write("baseline-red\n")
    sys.exit(1)
report("BASELINE GREEN")

survived = 0
for name, path, old, new in parse(open(mutants_file).read()):
    src = open(path).read()
    if src.count(old) != 1:
        report("%-12s INVALID  `old` occurs %d times in %s" % (name.split()[0], src.count(old), path))
        survived += 1
        continue
    backups[path] = src
    open(path, "w").write(src.replace(old, new, 1))
    status, detail = test()
    restore()
    verdict = {"RED": "KILLED", "GREEN": "SURVIVED"}.get(status, status)
    survived += verdict != "KILLED"
    report("%-12s %-11s %s%s" % (name.split()[0], verdict, " ".join(name.split()[1:]),
                                 ("  <- " + detail) if detail else ""))

run(["git", "checkout", "--", "static/generated/src/Obelisk/Generated/Static.hs"])
report("DONE: %d mutant(s) not killed" % survived)
open(os.path.join(out, "DONE"), "w").write("%d\n" % survived)
sys.exit(1 if survived else 0)
PY
