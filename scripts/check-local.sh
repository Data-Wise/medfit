#!/bin/sh
# Run the quick local package gate. Hosted R-CMD-check and coverage target main.
# Usage: scripts/check-local.sh [--tests-only | --full-tests [--two-workers | --exclude-local-only]]
# The default uses NOT_CRAN=false, then checks a tarball without rerunning tests
# or building vignettes. --full-tests runs only the NOT_CRAN=true source suite; with --exclude-local-only it leaves out the
# guarded local-only files, which scripts/check-local-full.sh runs once (the release recipe, scripts/check-release-local.sh).
# Follow the run.log path printed at startup for progress.
# Exit status: 0 = pass (notes allowed), 1 = gate failure, 2 = setup or usage error.

set -u

mode=${1:-check}
workers=1
if [ "$mode" = --full-tests ] && [ "$#" -eq 2 ] && [ "$2" = --two-workers ]; then
  workers=2
  shift
fi
exclude_local=no
if [ "$mode" = --full-tests ] && [ "$#" -eq 2 ] && [ "$2" = --exclude-local-only ]; then
  exclude_local=yes
  shift
fi
case "$mode:$#" in
  check:0 | --tests-only:1 | --full-tests:1) ;;
  *) echo "Usage: $0 [--tests-only | --full-tests [--two-workers | --exclude-local-only]]" >&2; exit 2 ;;
esac

# A marker counts only when set to something other than empty, false or 0.
marker_set() {
  case "${1:-}" in '' | false | FALSE | False | 0) return 1 ;; *) return 0 ;; esac
}

hosted_runner() {
  marker_set "${GITHUB_ACTIONS:-}" || marker_set "${GITLAB_CI:-}" || marker_set "${CIRCLECI:-}" ||
    marker_set "${TRAVIS:-}" || marker_set "${BUILDKITE:-}" || marker_set "${APPVEYOR:-}"
}

# Decide before any temp directory exists, whether or not CI is set. Log only yes/no, never the value.
ci_inherited=no
[ "${CI+x}" = x ] && ci_inherited=yes
if [ "$mode" = --full-tests ] && hosted_runner; then
  echo "check-local: --full-tests requires a local shell outside hosted CI" >&2
  exit 2
fi

if [ "$workers" -eq 2 ]; then
  # A hook can export Git's local repository state. Refuse redirected inputs.
  git_local_vars=$(git rev-parse --local-env-vars) || exit 2
  for git_var in $git_local_vars; do
    if printenv "$git_var" >/dev/null 2>&1; then
      echo "check-local: --two-workers requires Git repository environment overrides to be unset" >&2
      exit 2
    fi
  done
fi

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
root=$(CDPATH='' cd -- "$root" && pwd -P) || exit 2
pkg=$(sed -n 's/^Package: *//p' "$root/DESCRIPTION")
[ -n "$pkg" ] || { echo "check-local: no DESCRIPTION in $root" >&2; exit 2; }
scripts=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P) || exit 2

tmp=$(CDPATH='' cd -- "${TMPDIR:-/tmp}" && pwd) || exit 2
run=$(mktemp -d "${tmp%/}/${pkg}-check-local.XXXXXX") || exit 2
LOG="$run/run.log"
: > "$LOG" || exit 2
work="$run/work"
mkdir "$work" || exit 2

state=incomplete
child=''
started=$(date +%s)
initial_commit=unknown
initial_tree=unknown
initial_source_state=unknown

source_snapshot() {
  source_commit=$(git -C "$root" rev-parse --verify HEAD 2>/dev/null) || source_commit=unknown
  source_tree=unknown
  source_state=unknown
  [ "$source_commit" != unknown ] || return 0
  source_tree=$(git -C "$root" rev-parse --verify "$source_commit^{tree}" 2>/dev/null) || source_tree=unknown
  if [ "$source_tree" != unknown ] &&
    changes=$(git -C "$root" --no-optional-locks status --porcelain --untracked-files=normal --ignore-submodules=none) &&
    [ "$source_commit" = "$(git -C "$root" rev-parse --verify HEAD 2>/dev/null)" ]; then
    source_state=clean
    [ -z "$changes" ] || source_state=dirty
  fi
}

finish() {
  exit_status=$?
  trap - EXIT
  source_snapshot
  source_eligible=no
  if [ "$workers" -eq 1 ] && [ "$state" = passed ] && [ "$exit_status" -eq 0 ] &&
    [ "$scripts" = "$root/scripts" ] && [ ! -L "$0" ] && [ ! -L "$scripts/check-local-tests.R" ] &&
    [ "$initial_source_state" = clean ] && [ "$source_state" = clean ] &&
    [ "$source_commit" = "$initial_commit" ] && [ "$source_tree" = "$initial_tree" ]; then
    source_eligible=yes
  fi
  {
    printf 'source_end commit=%s tree=%s source_state=%s source_eligible=%s\n' \
      "$source_commit" "$source_tree" "$source_state" "$source_eligible"
    printf 'run finish time=%s seconds=%s status=%s exit=%s\n' \
      "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$(( $(date +%s) - started ))" "$state" "$exit_status"
  } >> "$LOG"
  rm -rf "$work"
  exit "$exit_status"
}

interrupt() {
  if [ -n "$child" ]; then
    kill -TERM "$child" 2>/dev/null || :
  fi
  exit "$1"
}

trap finish EXIT
trap 'interrupt 129' HUP
trap 'interrupt 130' INT
trap 'interrupt 143' TERM

run_phase() {
  phase=$1
  dir=$2
  shift 2
  phase_start=$(date +%s)
  printf 'phase %s start time=%s\n' "$phase" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" >> "$LOG"
  ( cd "$dir" && exec "$@" ) >> "$LOG" 2>&1 &
  child=$!
  wait "$child"
  phase_exit=$?
  child=''
  phase_seconds=$(( $(date +%s) - phase_start ))
  printf 'phase %s finish seconds=%s exit=%s\n' "$phase" "$phase_seconds" "$phase_exit" >> "$LOG"
  return "$phase_exit"
}

fail() {
  state=failed
  echo "check-local: FAIL ($1) -- see $LOG"
  exit 1
}

# testthat writes a new snapshot and passes unless CI is true, so a full run must see the file itself. Two-worker mode
# makes the same check on its clones. Without a Git checkout there is nothing to compare with.
snapshots_clean() {
  git -C "$root" rev-parse --verify HEAD >/dev/null 2>&1 || return 0
  snaps=$(git -C "$root" --no-optional-locks status --porcelain --untracked-files=no -- tests/testthat/_snaps) || return 1
  # ls-files without exclude options also lists a new snapshot that a personal ignore rule hides from status.
  snaps=$snaps$(git -C "$root" ls-files --others -- tests/testthat/_snaps) || return 1
  [ -n "$snaps" ] || return 0
  printf 'snapshots changed or not committed:\n%s\n' "$snaps" >> "$LOG"
  return 1
}

ci_cleared=no
unset MEDFIT_EXCLUDE_LOCAL_ONLY
if [ "$exclude_local" = yes ]; then
  export MEDFIT_EXCLUDE_LOCAL_ONLY=1
fi
if [ "$mode" = --full-tests ]; then
  export NOT_CRAN=true
  # A skipped local-only file can lose its snapshots during testthat cleanup.
  # Hosted markers were refused above; clear only an inherited local CI flag.
  if [ "$ci_inherited" = yes ]; then
    unset CI
    ci_cleared=yes
  fi
else
  export NOT_CRAN=false
  export _R_CHECK_FORCE_SUGGESTS_=false
fi
echo "check-local: $pkg (NOT_CRAN=$NOT_CRAN), log: $LOG"
source_snapshot
initial_commit=$source_commit
initial_tree=$source_tree
initial_source_state=$source_state
{
  printf 'run start time=%s mode=%s root=%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$mode" "$root"
  printf 'commit=%s tree=%s source_state=%s\n' "$initial_commit" "$initial_tree" "$initial_source_state"
  printf 'runner=%s\n' "$scripts/check-local.sh"
  printf 'NOT_CRAN=%s R_CHECK_FORCE_SUGGESTS=%s\n' "$NOT_CRAN" "${_R_CHECK_FORCE_SUGGESTS_-unset}"
  printf 'CI_inherited=%s\n' "$ci_inherited"
  printf 'CI_cleared=%s\n' "$ci_cleared"
  printf 'exclude_local_only=%s\n' "$exclude_local"
  printf 'Rscript=%s R=%s\n' "$(command -v Rscript)" "$(command -v R)"
} >> "$LOG"

if [ "$workers" -eq 2 ]; then
  if command -v python3.12 >/dev/null 2>&1; then
    run_phase parallel-tests "$root" python3.12 "$scripts/check-local-workers.py" "$work" "$initial_commit"
    parallel_exit=$?
  else
    parallel_exit=2
  fi
  case "$parallel_exit" in
    0) ;;
    2)
      echo "check-local: two-worker verification unavailable, running serial" | tee -a "$LOG"
      workers=1
      ;;
    *) fail "parallel tests" ;;
  esac
fi
if [ "$workers" -eq 1 ]; then
  run_phase tests "$root" Rscript -e 'source(commandArgs(TRUE)[1L])' "$scripts/check-local-tests.R" || fail "tests"
  if [ "$mode" = --full-tests ]; then
    snapshots_clean || fail "uncommitted snapshots in tests/testthat/_snaps"
  fi
fi
test_seconds=$phase_seconds
if [ "$mode" != check ]; then
  state=passed
  echo "check-local: PASS (tests only, ${test_seconds}s)"
  exit 0
fi

run_phase build "$work" R CMD build --no-manual --no-build-vignettes "$root" || fail "build"
build_seconds=$phase_seconds
tarball=''
for f in "$work"/"$pkg"_*.tar.gz; do [ -f "$f" ] && tarball=$f && break; done
[ -n "$tarball" ] || fail "build, no tarball"

check_exit=0
run_phase check "$work" R CMD check --no-manual --ignore-vignettes --no-tests --output="$work" "$tarball" ||
  check_exit=$?
check_log="$work/$pkg.Rcheck/00check.log"
status=$(grep '^Status:' "$check_log" 2>/dev/null | head -n 1)

case "$status" in
  *ERROR* | *WARNING* | '') check_exit=1 ;;
esac
if [ "$check_exit" -ne 0 ]; then
  if cp "$check_log" "$run/00check.log" 2>/dev/null; then
    echo "check-local: see $run/00check.log"
  fi
  fail "check, ${status:-no Status line}"
fi

state=passed
echo "check-local: PASS (tests ${test_seconds}s, check $((build_seconds + phase_seconds))s) $status"
