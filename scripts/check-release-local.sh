#!/bin/sh
# Release verification on this machine in about 16 minutes instead of 41: the NOT_CRAN=true suite without the local-only
# files (scripts/check-local.sh --full-tests --exclude-local-only, one core) runs at the same time as the local-only
# testthat files of scripts/check-local-full.sh (five workers); the simulation gates start only when the suite has
# finished green and then run alone, as before. Every test file runs once. Needs a clean tree at the release commit.
# Usage: scripts/check-release-local.sh [--workers N]
# Partial runs (--dry-run, --tests-only, --gates-only) are refused: they are not release evidence.
# Exit status: 0 = both passed, 1 = a failure, 2 = setup error. SIGINT, SIGTERM and SIGHUP stop both jobs and everything
# they started.
set -u
for arg in "$@"; do
  case "$arg" in
    --dry-run | --tests-only | --gates-only)
      echo "check-release-local: $arg is not release evidence; run scripts/check-local-full.sh directly for a partial run" >&2
      exit 2 ;;
  esac
done
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "check-release-local: not in a git tree" >&2; exit 2; }
cd "$root" || exit 2
# Tracked changes and untracked files (other than receipts) can both change what the tests and gates load.
dirty=$(git status --porcelain --untracked-files=all | grep -v '^?? planning/local-full-runs/' || true)
[ -z "$dirty" ] || { echo "check-release-local: working tree is dirty (tracked changes or untracked files)" >&2; exit 2; }
out=$(mktemp -d "${TMPDIR:-/tmp}/medfit-release-local.XXXXXX") || exit 2
head=$(git rev-parse HEAD)
echo "check-release-local: $head, logs in $out"

# Stop a process and every descendant (test workers, gate workers): children first, so none is reparented before it is signalled.
kill_tree() {
  for child in $(pgrep -P "$1" 2>/dev/null); do
    kill_tree "$child"
  done
  kill "$1" 2>/dev/null
}

suite=''
tier=''
stop() {
  [ -z "$tier" ] || kill_tree "$tier"
  [ -z "$suite" ] || kill_tree "$suite"
  exit "$1"
}
trap 'stop 130' INT
trap 'stop 143' TERM
trap 'stop 129' HUP

# The suite runs in its own subshell and records its exit status in suite.rc (written whole, then moved into place).
(
  sh scripts/check-local.sh --full-tests --exclude-local-only > "$out/suite.log" 2>&1 &
  p=$!
  trap 'kill_tree "$p"; echo 143 > "$out/suite.rc.tmp"; mv "$out/suite.rc.tmp" "$out/suite.rc"; exit 143' TERM HUP INT
  wait "$p"
  echo $? > "$out/suite.rc.tmp"
  mv "$out/suite.rc.tmp" "$out/suite.rc"
) &
suite=$!

# The gates write dated CSV files into tests/sim/results, which some suite tests read: the tier waits for the suite.
sh scripts/check-local-full.sh --gates-wait-file "$out/suite.rc" --gates-wait-pid "$suite" --suite-log "$out/suite.log" \
  "$@" > "$out/tier.log" 2>&1 &
tier=$!
wait "$tier"
tier_rc=$?
tier=''
wait "$suite"
suite=''
suite_rc=$(cat "$out/suite.rc" 2>/dev/null)
[ -n "$suite_rc" ] || suite_rc=1

tail -n 2 "$out/suite.log"
tail -n 3 "$out/tier.log"
dirty=$(git status --porcelain --untracked-files=no)
[ -z "$dirty" ] || { echo "check-release-local: tracked files changed during the run" >&2; tier_rc=1; }
# The local-only files can also write a new snapshot, which testthat passes outside CI.
snaps=$(git status --porcelain --untracked-files=all -- tests/testthat/_snaps)
[ -z "$snaps" ] || { echo "check-release-local: uncommitted snapshots: $snaps" >&2; tier_rc=1; }
[ "$(git rev-parse HEAD)" = "$head" ] || { echo "check-release-local: HEAD moved during the run" >&2; tier_rc=1; }
if [ "$suite_rc" -eq 0 ] && [ "$tier_rc" -eq 0 ]; then
  echo "check-release-local: GREEN at $head (suite and local-only tier)"
  exit 0
fi
echo "check-release-local: RED (suite exit $suite_rc, tier exit $tier_rc); logs in $out" >&2
exit 1
