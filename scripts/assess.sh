#!/bin/sh
# Build the package from this checkout and assess the tarball the way CRAN would, in one command.
# Usage: scripts/assess.sh [--offline] [--skip-suggests-only] [--skip-emulation] [--keep-going]
#   --offline              no network: skips the remote incoming checks and urlchecker
#   --skip-suggests-only   skip the second check with _R_CHECK_DEPENDS_ONLY_/_R_CHECK_SUGGESTS_ONLY_
#   --skip-emulation       skip the locale-emul phase (installs the tarball and reruns its tests, so it takes minutes)
#   --keep-going           run every phase even after one fails (default stops at a failed build)
# Phases: build, cran (R CMD check --as-cran --run-donttest, NOT_CRAN unset), suggests-only, locale-use (a
# static scan), locale-emul (the tarball's tests with Sys.setlocale() accepting a locale without changing it, as
# on CRAN's macOS builders; scripts/emulate-locale.R), urls, spelling.
# Writes only to a temporary run directory (logs and result.tsv; set ASSESS_RUN_DIR to choose it); the checkout
# is never modified.
# The one-line verdicts are OK, NOTE, WARNING, ERROR, FAIL, SKIP. Exit status: 0 = no WARNING, ERROR or FAIL
# (NOTEs are listed, since CRAN reads them), 1 = any WARNING, ERROR or FAIL, 2 = setup or usage error.
# From R: source("scripts/assess.R"); assess().
set -u

offline=no
suggests_only=yes
emulation=yes
keep_going=no
for arg in "$@"; do
  case "$arg" in
    --offline) offline=yes ;;
    --skip-suggests-only) suggests_only=no ;;
    --skip-emulation) emulation=no ;;
    --keep-going) keep_going=yes ;;
    *) echo "Usage: $0 [--offline] [--skip-suggests-only] [--skip-emulation] [--keep-going]" >&2; exit 2 ;;
  esac
done

here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P) || exit 2
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
root=$(CDPATH='' cd -- "$root" && pwd -P) || exit 2
[ -f "$root/DESCRIPTION" ] || { echo "assess: no DESCRIPTION in $root" >&2; exit 2; }
pkg=$(sed -n 's/^Package: *//p' "$root/DESCRIPTION")
version=$(sed -n 's/^Version: *//p' "$root/DESCRIPTION")
[ -n "$pkg" ] && [ -n "$version" ] || { echo "assess: Package or Version missing in DESCRIPTION" >&2; exit 2; }

tmp=$(CDPATH='' cd -- "${TMPDIR:-/tmp}" && pwd) || exit 2
if [ -n "${ASSESS_RUN_DIR:-}" ]; then
  run=$ASSESS_RUN_DIR
  mkdir -p "$run" || exit 2
else
  run=$(mktemp -d "${tmp%/}/${pkg}-assess.XXXXXX") || exit 2
fi
LOG="$run/run.log"
RESULT="$run/result.tsv"
: > "$LOG"
printf 'phase\tverdict\tseconds\tdetail\n' > "$RESULT"

branch=$(git -C "$root" branch --show-current 2>/dev/null || true)
commit=$(git -C "$root" rev-parse --short HEAD 2>/dev/null || echo unknown)
dirty=clean
if [ -n "$(git -C "$root" status --porcelain 2>/dev/null)" ]; then dirty=dirty; fi
echo "assess: $pkg $version  branch=${branch:-detached} commit=$commit tree=$dirty"
echo "assess: run dir $run"
echo "assess: R $(R --version | sed -n '1s/^R version \([0-9.]*\).*/\1/p')"

worst=0   # 0 ok, 1 failed
record() { # phase verdict seconds detail
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$RESULT"
  printf '  %-15s %-8s %5ss  %s\n' "$1" "$2" "$3" "$4"
  case "$2" in WARNING | ERROR | FAIL) worst=1 ;; esac
}

stamp() { date +%s; }

# Summarize one R CMD check output directory: verdict, counts, test line, the NOTE headings.
summarize_check() { # phase outdir t0
  phase=$1
  dir=$2
  t0=$3
  secs=$(( $(stamp) - t0 ))
  clog="$dir/$pkg.Rcheck/00check.log"
  if [ ! -f "$clog" ]; then
    record "$phase" ERROR "$secs" "no 00check.log (check did not finish)"
    return
  fi
  status=$(sed -n 's/^Status: *//p' "$clog" | tail -1)
  [ -n "$status" ] || status="no Status line"
  case "$status" in
    OK) verdict=OK ;;
    *ERROR*) verdict=ERROR ;;
    *WARNING*) verdict=WARNING ;;
    *NOTE*) verdict=NOTE ;;
    *) verdict=ERROR ;;
  esac
  tests=''
  for f in "$dir/$pkg.Rcheck/tests/testthat.Rout" "$dir/$pkg.Rcheck/tests/testthat.Rout.fail"; do
    [ -f "$f" ] && tests=$(grep -E '^\[ FAIL [0-9]+' "$f" | tail -1) && break
  done
  record "$phase" "$verdict" "$secs" "${status}${tests:+; $tests}"
  grep -E '^\* checking .*\.\.\. (NOTE|WARNING|ERROR)' "$clog" | sed 's/^\* checking /      - /' || true
  # The text under each NOTE or WARNING is what CRAN reads; print up to three lines after each heading.
  awk '/^\* checking .*\.\.\. (NOTE|WARNING)/ {n = 3; next} n > 0 && !/^\*/ && NF {print "        " $0; n--; next} /^\*/ {n = 0}' "$clog" || true
}

# --- build ------------------------------------------------------------------------------------------------
t0=$(stamp)
work="$run/work"
mkdir -p "$work"
( cd "$work" && R CMD build --no-manual --no-build-vignettes "$root" ) >> "$LOG" 2>&1
tarball=$(ls "$work"/"${pkg}"_*.tar.gz 2>/dev/null | head -1)
if [ -z "$tarball" ]; then
  record build ERROR "$(( $(stamp) - t0 ))" "R CMD build failed, see $LOG"
  if [ "$keep_going" = no ]; then
    echo "assess: FAIL (build)"
    echo "assess: results $RESULT"
    exit 1
  fi
else
  size=$(wc -c < "$tarball" | tr -d ' ')
  record build OK "$(( $(stamp) - t0 ))" "$(basename "$tarball") ${size} bytes"
fi

# --- cran -------------------------------------------------------------------------------------------------
if [ -n "$tarball" ]; then
  t0=$(stamp)
  mkdir -p "$run/cran"
  if [ "$offline" = yes ]; then remote=false; else remote=true; fi
  env -u NOT_CRAN \
    _R_CHECK_CRAN_INCOMING_=true _R_CHECK_CRAN_INCOMING_REMOTE_=$remote _R_CHECK_LIMIT_CORES_=TRUE \
    R CMD check --as-cran --run-donttest --no-manual --output="$run/cran" "$tarball" >> "$LOG" 2>&1
  summarize_check cran "$run/cran" "$t0"

  # --- suggests-only ---------------------------------------------------------------------------------------
  if [ "$suggests_only" = yes ]; then
    t0=$(stamp)
    mkdir -p "$run/suggests"
    env -u NOT_CRAN \
      _R_CHECK_CRAN_INCOMING_=true _R_CHECK_CRAN_INCOMING_REMOTE_=$remote _R_CHECK_LIMIT_CORES_=TRUE \
      _R_CHECK_DEPENDS_ONLY_=true _R_CHECK_SUGGESTS_ONLY_=true \
      R CMD check --as-cran --run-donttest --no-manual --output="$run/suggests" "$tarball" >> "$LOG" 2>&1
    summarize_check suggests-only "$run/suggests" "$t0"
  else
    record suggests-only SKIP 0 "--skip-suggests-only"
  fi
else
  record cran SKIP 0 "no tarball"
  record suggests-only SKIP 0 "no tarball"
fi

# --- locale-use -------------------------------------------------------------------------------------------
# testthat pins collation to C inside tests, so running a suite under other locales cannot expose a collation
# assumption. What does fail on CRAN's builders is a test that changes the locale itself and then assumes the
# platform honors it (the 0.21.3 macOS ERROR: Sys.setlocale("LC_COLLATE", "en_US.UTF-8") succeeded, sort() still
# gave C order). So list every test that touches the locale and label each file: guarded (a non-comment line
# contains collation_is_c(), the helper that skips where the locale is accepted but not honored), exempt (named in the
# locale_guard_exempt table of tests/testthat/test-locale-guard.R, which says why it needs no guard), or
# unguarded. OK when every such file is guarded or exempt; otherwise NOTE naming the unguarded files only. NOTE,
# never a failure: a human decides whether a guard is really right.
t0=$(stamp)
hits=''
for d in "$root/tests"; do
  [ -d "$d" ] || continue
  hits=$(grep -rnE 'Sys\.setlocale|Sys\.setenv\([^)]*LC_|local_collate|with_collate|local_locale|with_locale|LC_(ALL|COLLATE|CTYPE)' "$d" \
    --include='*.R' --include='*.r' 2>/dev/null | grep -v '^[^:]*:[0-9]*: *#' | sed "s|^$root/||" || true)
done
if [ -z "$hits" ]; then
  record locale-use OK "$(( $(stamp) - t0 ))" "no test changes the locale"
else
  exempt_names=''
  if [ -f "$root/tests/testthat/test-locale-guard.R" ]; then
    exempt_names=$(sed -n '/^locale_guard_exempt/,/^)/p' "$root/tests/testthat/test-locale-guard.R" \
      | grep -o '"test-[^"]*\.R"' | tr -d '"' || true)
  fi
  files=$(printf '%s\n' "$hits" | cut -d: -f1 | sort -u)
  nfiles=0
  nguarded=0
  nexempt=0
  unguarded=''
  for f in $files; do
    nfiles=$((nfiles + 1))
    if grep -v '^ *#' "$root/$f" | grep -qF 'collation_is_c('; then
      nguarded=$((nguarded + 1))
    elif [ -n "$exempt_names" ] && printf '%s\n' "$exempt_names" | grep -qxF "$(basename "$f")"; then
      nexempt=$((nexempt + 1))
    else
      unguarded="$unguarded$f
"
    fi
  done
  if [ -z "$unguarded" ]; then
    record locale-use OK "$(( $(stamp) - t0 ))" "$nfiles test file(s) change the locale: $nguarded guarded, $nexempt exempt"
  else
    nunguarded=$((nfiles - nguarded - nexempt))
    record locale-use NOTE "$(( $(stamp) - t0 ))" "$nunguarded of $nfiles test file(s) change the locale without a guard ($nguarded guarded, $nexempt exempt); each needs a guard for platforms that accept it but do not honor it"
    printf '%s' "$unguarded" | while IFS= read -r f; do
      printf '      - %s (%d line(s))\n' "$f" "$(printf '%s\n' "$hits" | cut -d: -f1 | grep -cxF "$f")"
    done
  fi
fi

# --- locale-emul ------------------------------------------------------------------------------------------
# Install the tarball and run its tests as CRAN's macOS builders see the locale: collation C, and Sys.setlocale()
# accepts a locale without changing it (scripts/emulate-locale.R). That reproduces the 0.21.3 failure, a test that
# sets LC_COLLATE and then asserts a locale-aware sort. The ctype stays UTF-8 (a plain LC_ALL=C makes unrelated
# README reading tests fail, and CRAN's farm uses UTF-8 locales). It emulates only "accepted but not honored".
emul="$here/emulate-locale.R"
if [ "$emulation" = no ]; then
  record locale-emul SKIP 0 "--skip-emulation"
elif [ -z "$tarball" ]; then
  record locale-emul SKIP 0 "no tarball"
elif [ ! -f "$emul" ]; then
  record locale-emul ERROR 0 "scripts/emulate-locale.R not found next to assess.sh"
else
  t0=$(stamp)
  edir="$run/locale-emul"
  mkdir -p "$edir/lib"
  tar -xzf "$tarball" -C "$edir" "$pkg/tests" >> "$LOG" 2>&1 || true
  if [ ! -d "$edir/$pkg/tests/testthat" ]; then
    record locale-emul SKIP 0 "no tests/testthat in the tarball"
  elif ! R CMD INSTALL --no-docs --library="$edir/lib" "$tarball" >> "$LOG" 2>&1; then
    record locale-emul ERROR "$(( $(stamp) - t0 ))" "R CMD INSTALL of the tarball failed, see $LOG"
  else
    utf8=en_US.UTF-8
    if command -v locale > /dev/null 2>&1 && ! locale -a 2> /dev/null | grep -qi '^en_US\.utf-\{0,1\}8$'; then
      utf8=C.UTF-8
    fi
    env -u NOT_CRAN -u LC_ALL -u LANG LC_COLLATE=C LC_CTYPE="$utf8" _R_CHECK_LIMIT_CORES_=TRUE R_LIBS="$edir/lib${R_LIBS:+:$R_LIBS}" \
      Rscript "$emul" "$pkg" "$edir/$pkg/tests" > "$edir/emulate.out" 2>&1
    cat "$edir/emulate.out" >> "$LOG"
    summary=$(grep -E '^FAIL [0-9]+ \| SKIP [0-9]+ \| PASS [0-9]+' "$edir/emulate.out" | tail -1)
    secs=$(( $(stamp) - t0 ))
    if [ -z "$summary" ]; then
      record locale-emul ERROR "$secs" "the emulated run did not finish, see $LOG"
    elif printf '%s\n' "$summary" | grep -q '^FAIL 0 '; then
      record locale-emul OK "$secs" "$summary (collation C, Sys.setlocale accepted but ignored)"
    else
      record locale-emul ERROR "$secs" "$summary (collation C, Sys.setlocale accepted but ignored)"
      grep -E '^  FAILED ' "$edir/emulate.out" | sed 's/^  FAILED /      - /'
    fi
  fi
fi

# --- urls and spelling ------------------------------------------------------------------------------------
have_pkg() { Rscript -e 'quit(status = !requireNamespace(commandArgs(TRUE)[1L], quietly = TRUE))' "$1" >/dev/null 2>&1; }

if [ "$offline" = yes ]; then
  record urls SKIP 0 "--offline"
elif have_pkg urlchecker; then
  t0=$(stamp)
  out=$(cd "$root" && Rscript -e 'r <- urlchecker::url_check(); if (nrow(r)) { print(r); quit(status = 1) }' 2>&1)
  if [ $? -eq 0 ]; then record urls OK "$(( $(stamp) - t0 ))" "all URLs correct"; else
    printf '%s\n' "$out" >> "$LOG"
    record urls FAIL "$(( $(stamp) - t0 ))" "urlchecker found problems, see $LOG"
  fi
else
  record urls SKIP 0 "urlchecker is not installed"
fi

if have_pkg spelling; then
  t0=$(stamp)
  out=$(cd "$root" && Rscript -e 'r <- spelling::spell_check_package(); if (nrow(r)) { print(r); quit(status = 1) }' 2>&1)
  if [ $? -eq 0 ]; then record spelling OK "$(( $(stamp) - t0 ))" "no spelling errors"; else
    printf '%s\n' "$out" >> "$LOG"
    record spelling FAIL "$(( $(stamp) - t0 ))" "spelling found problems, see $LOG"
  fi
else
  record spelling SKIP 0 "spelling is not installed"
fi

if [ "$worst" -eq 0 ]; then echo "assess: PASS (no WARNING, ERROR or FAIL)"; else echo "assess: FAIL"; fi
echo "assess: results $RESULT"
exit "$worst"
