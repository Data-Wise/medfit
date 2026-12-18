#!/bin/sh
# Release verification on this machine in about 16 minutes instead of 41: the NOT_CRAN=true suite without the local-only
# files (scripts/check-local.sh --full-tests --exclude-local-only, one core) runs at the same time as the local-only
# testthat files of scripts/check-local-full.sh (five workers); the simulation gates then run alone, as before. Every
# test file runs once. Needs a clean tree at the release commit.
# Usage: scripts/check-release-local.sh [--reuse-from RECEIPT.md] [check-local-full.sh options]
# With --reuse-from the local-only tier is not run: check-local-full.R checks that nothing since that receipt's commit
# can change it, and writes a REUSED receipt (the suite still runs). Exit status: 0 = both passed, 1 = a failure.
set -u
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "check-release-local: not in a git tree" >&2; exit 2; }
cd "$root" || exit 2
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "check-release-local: working tree is dirty" >&2; exit 2; }
out=$(mktemp -d "${TMPDIR:-/tmp}/medfit-release-local.XXXXXX") || exit 2
head=$(git rev-parse HEAD)
echo "check-release-local: $head, logs in $out"

sh scripts/check-local.sh --full-tests --exclude-local-only > "$out/suite.log" 2>&1 &
suite=$!
sh scripts/check-local-full.sh "$@" > "$out/tier.log" 2>&1
tier_rc=$?
wait "$suite"
suite_rc=$?

tail -n 2 "$out/suite.log"
tail -n 3 "$out/tier.log"
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "check-release-local: tracked files changed during the run" >&2; tier_rc=1; }
if [ "$suite_rc" -eq 0 ] && [ "$tier_rc" -eq 0 ]; then
  echo "check-release-local: GREEN at $head (suite and local-only tier)"
  exit 0
fi
echo "check-release-local: RED (suite exit $suite_rc, tier exit $tier_rc); logs in $out" >&2
exit 1
