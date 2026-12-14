#!/bin/sh
# Exercise scripts/assess.sh on disposable git checkouts of a tiny package. Each planted defect must change the
# result: a failing test fails the cran phase, an unguarded Suggests use fails only the suggests-only phase, and a
# missing DESCRIPTION is a setup error. A test that changes the locale is listed as a NOTE, and one that then asserts
# a locale-aware result fails the locale-emul phase unless it skips where the locale is accepted but not honored.
set -eu

scripts=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fixture() { # dir
  mkdir -p "$1/R" "$1/tests/testthat" "$1/scripts"
  cp "$scripts/assess.sh" "$scripts/emulate-locale.R" "$1/scripts/"
  cat > "$1/DESCRIPTION" <<'DESCRIPTION'
Package: assessfixture
Title: Fixture for the Assess Script
Version: 0.0.1
Authors@R: person("Assess", "Fixture", role = c("aut", "cre"), email = "assess@example.org")
Description: A tiny package that the assess script test builds and checks.
License: GPL-3
Suggests: testthat, numDeriv
Config/testthat/edition: 3
DESCRIPTION
  printf 'export(one)\n' > "$1/NAMESPACE"
  printf '#'"'"' One\n#'"'"' @return 1\n#'"'"' @export\none <- function() 1\n' > "$1/R/one.R"
  printf 'library(testthat)\nlibrary(assessfixture)\ntest_check("assessfixture")\n' > "$1/tests/testthat.R"
  cat > "$1/tests/testthat/test-one.R" <<'R'
test_that("one is one", expect_equal(one(), 1))
R
  mkdir -p "$1/man"
  cat > "$1/man/one.Rd" <<'RD'
\name{one}
\alias{one}
\title{One}
\usage{
one()
}
\value{
The number one.
}
\description{
Returns one.
}
\examples{
one()
}
RD
  printf '^scripts$\n' > "$1/.Rbuildignore"
  (
    cd "$1"
    git init -q
    git add -A
    git -c user.name=fixture -c user.email=fixture@example.org commit -q -m fixture
  )
}

run_assess() { # dir out args...
  dir=$1
  out=$2
  shift 2
  set +e
  (cd "$dir" && TMPDIR="$tmp" sh scripts/assess.sh "$@") > "$out" 2>&1
  status=$?
  set -e
  return "$status"
}

require_text() { # pattern file
  if ! grep -Eq -e "$1" "$2"; then
    printf 'Expected %s in %s\n' "$1" "$2" >&2
    cat "$2" >&2
    exit 1
  fi
}

# 1. A clean package passes, and the table names every phase.
fixture "$tmp/clean"
status=0
run_assess "$tmp/clean" "$tmp/clean.out" --offline || status=$?
[ "$status" -eq 0 ] || { echo "clean fixture should pass, got exit $status" >&2; cat "$tmp/clean.out" >&2; exit 1; }
require_text 'assess: PASS' "$tmp/clean.out"
require_text 'build +OK' "$tmp/clean.out"
require_text 'cran +(OK|NOTE)' "$tmp/clean.out"
require_text 'suggests-only +(OK|NOTE)' "$tmp/clean.out"
require_text 'urls +SKIP' "$tmp/clean.out"
require_text 'tree=clean' "$tmp/clean.out"
require_text 'PASS [0-9]+' "$tmp/clean.out"
require_text 'locale-emul +OK' "$tmp/clean.out"

# 2. A failing test fails the cran phase and the run.
fixture "$tmp/badtest"
printf 'test_that("one is two", expect_equal(one(), 2))\n' >> "$tmp/badtest/tests/testthat/test-one.R"
status=0
run_assess "$tmp/badtest" "$tmp/badtest.out" --offline --skip-suggests-only --skip-emulation || status=$?
[ "$status" -eq 1 ] || { echo "failing test should exit 1, got $status" >&2; cat "$tmp/badtest.out" >&2; exit 1; }
require_text 'cran +ERROR' "$tmp/badtest.out"
require_text 'FAIL 1' "$tmp/badtest.out"
require_text 'suggests-only +SKIP' "$tmp/badtest.out"
require_text 'assess: FAIL' "$tmp/badtest.out"

# 3. A Suggests package used without a guard passes the cran phase and fails only the suggests-only phase.
fixture "$tmp/suggests"
# (testthat turns a missing Suggests package in a test into a SKIP, so the planted use is in an example.)
cat > "$tmp/suggests/man/one.Rd" <<'RD'
\name{one}
\alias{one}
\title{One}
\usage{
one()
}
\value{
The number one.
}
\description{
Returns one.
}
\examples{
one()
numDeriv::grad(function(x) x, 1)
}
RD
(cd "$tmp/suggests" && git add -A && git -c user.name=fixture -c user.email=fixture@example.org commit -q -m "plant unguarded Suggests use")
status=0
run_assess "$tmp/suggests" "$tmp/suggests.out" --offline --skip-emulation || status=$?
[ "$status" -eq 1 ] || { echo "unguarded Suggests should exit 1, got $status" >&2; cat "$tmp/suggests.out" >&2; exit 1; }
require_text 'cran +(OK|NOTE)' "$tmp/suggests.out"
require_text 'suggests-only +ERROR' "$tmp/suggests.out"

# 4. An uncommitted change is reported, and the checkout is not modified by the run.
fixture "$tmp/dirty"
printf '# extra\n' >> "$tmp/dirty/R/one.R"
before=$(cd "$tmp/dirty" && git status --porcelain)
run_assess "$tmp/dirty" "$tmp/dirty.out" --offline --skip-suggests-only --skip-emulation || true
require_text 'tree=dirty' "$tmp/dirty.out"
after=$(cd "$tmp/dirty" && git status --porcelain)
[ "$before" = "$after" ] || { echo "assess modified the checkout" >&2; exit 1; }

# 5. A test that changes the locale is listed (NOTE, still exit 0); a clean package reports OK.
require_text 'locale-use +OK' "$tmp/clean.out"
fixture "$tmp/locale"
printf 'test_that("sets a locale", { old <- Sys.getlocale("LC_COLLATE"); Sys.setlocale("LC_COLLATE", "C"); Sys.setlocale("LC_COLLATE", old); succeed() })\n' >> "$tmp/locale/tests/testthat/test-one.R"
status=0
run_assess "$tmp/locale" "$tmp/locale.out" --offline --skip-suggests-only --skip-emulation || status=$?
[ "$status" -eq 0 ] || { echo "a locale-changing test should only be a NOTE, got exit $status" >&2; cat "$tmp/locale.out" >&2; exit 1; }
require_text 'locale-use +NOTE' "$tmp/locale.out"
require_text 'tests/testthat/test-one.R \(1 line' "$tmp/locale.out"

# 5b. A test file that uses collation_is_c() is labeled guarded, and the phase is OK.
fixture "$tmp/lguard"
cat >> "$tmp/lguard/tests/testthat/test-one.R" <<'R'
collation_is_c <- function() identical(sort(c("a", "B"), method = "shell"), c("B", "a"))
test_that("guarded locale", {
  skip_if(collation_is_c(), "locale accepted but not honored")
  Sys.setlocale("LC_COLLATE", "en_US.UTF-8")
  succeed()
})
R
status=0
run_assess "$tmp/lguard" "$tmp/lguard.out" --offline --skip-suggests-only --skip-emulation || status=$?
[ "$status" -eq 0 ] || { echo "a guarded locale test should exit 0, got $status" >&2; cat "$tmp/lguard.out" >&2; exit 1; }
require_text 'locale-use +OK .*1 guarded, 0 exempt' "$tmp/lguard.out"

# 5c. A file named in locale_guard_exempt (tests/testthat/test-locale-guard.R) is labeled exempt without a guard.
fixture "$tmp/lexempt"
printf 'test_that("sets a locale", { Sys.setlocale("LC_COLLATE", "C"); succeed() })\n' >> "$tmp/lexempt/tests/testthat/test-one.R"
printf 'locale_guard_exempt <- c("test-one.R" = "reason")\n' > "$tmp/lexempt/tests/testthat/test-locale-guard.R"
status=0
run_assess "$tmp/lexempt" "$tmp/lexempt.out" --offline --skip-suggests-only --skip-emulation || status=$?
[ "$status" -eq 0 ] || { echo "an exempt locale test should exit 0, got $status" >&2; cat "$tmp/lexempt.out" >&2; exit 1; }
require_text 'locale-use +OK .*0 guarded, 1 exempt' "$tmp/lexempt.out"

# 5d. One guarded and one unguarded file: NOTE, and only the unguarded file is named.
fixture "$tmp/lmixed"
printf 'collation_is_c <- function() FALSE\ntest_that("guarded", { skip_if(collation_is_c()); Sys.setlocale("LC_COLLATE", "C"); succeed() })\n' >> "$tmp/lmixed/tests/testthat/test-one.R"
printf '# TODO use collation_is_c() here (a comment is not a guard)\ntest_that("bare", { Sys.setlocale("LC_COLLATE", "C"); succeed() })\n' > "$tmp/lmixed/tests/testthat/test-two.R"
status=0
run_assess "$tmp/lmixed" "$tmp/lmixed.out" --offline --skip-suggests-only --skip-emulation || status=$?
[ "$status" -eq 0 ] || { echo "a mixed locale case should only be a NOTE, got exit $status" >&2; cat "$tmp/lmixed.out" >&2; exit 1; }
require_text 'locale-use +NOTE .*1 of 2' "$tmp/lmixed.out"
require_text 'tests/testthat/test-two\.R \(1 line' "$tmp/lmixed.out"
if grep -q 'test-one\.R (' "$tmp/lmixed.out"; then
  echo "the guarded file must not be listed" >&2; cat "$tmp/lmixed.out" >&2; exit 1
fi

# 6. A test that sets LC_COLLATE and then asserts a locale-aware sort fails locale-emul (Sys.setlocale() accepts the
# locale without changing it, as on CRAN's macOS builders), and the failing test is named. Skipping where the sort
# is still in C order makes it pass. --skip-emulation skips the phase.
fixture "$tmp/emulfail"
cat >> "$tmp/emulfail/tests/testthat/test-one.R" <<'R'
test_that("locale-aware sort", {
  Sys.setlocale("LC_COLLATE", "en_US.UTF-8")
  expect_identical(sort(c("a", "B"), method = "shell"), c("a", "B"))
})
R
status=0
run_assess "$tmp/emulfail" "$tmp/emulfail.out" --offline --skip-suggests-only || status=$?
[ "$status" -eq 1 ] || { echo "an unguarded locale assumption should exit 1, got $status" >&2; cat "$tmp/emulfail.out" >&2; exit 1; }
require_text 'locale-emul +ERROR' "$tmp/emulfail.out"
require_text 'test-one\.R: locale-aware sort' "$tmp/emulfail.out"
require_text 'FAIL 1 \| SKIP 0' "$tmp/emulfail.out"

fixture "$tmp/emulskip"
cat >> "$tmp/emulskip/tests/testthat/test-one.R" <<'R'
test_that("locale-aware sort", {
  Sys.setlocale("LC_COLLATE", "en_US.UTF-8")
  skip_if(identical(sort(c("a", "B"), method = "shell"), c("B", "a")), "locale accepted but not honored")
  expect_identical(sort(c("a", "B"), method = "shell"), c("a", "B"))
})
R
status=0
run_assess "$tmp/emulskip" "$tmp/emulskip.out" --offline --skip-suggests-only || status=$?
[ "$status" -eq 0 ] || { echo "a guarded locale assumption should pass, got $status" >&2; cat "$tmp/emulskip.out" >&2; exit 1; }
require_text 'locale-emul +OK' "$tmp/emulskip.out"
require_text 'SKIP 1' "$tmp/emulskip.out"

status=0
run_assess "$tmp/emulfail" "$tmp/emulfail2.out" --offline --skip-suggests-only --skip-emulation || status=$?
require_text 'locale-emul +SKIP' "$tmp/emulfail2.out"

# 6b. A dependency that lives only in the caller's R_LIBS must still be found by the locale-emul phase, which puts its
# own library first. Planted defect: the phase replaced R_LIBS instead of prefixing it, so the emulated run could not
# load the package and ended with "did not finish" (found running assess.sh under an R from rig with a scratch library).
mkdir -p "$tmp/deplib" "$tmp/depsrc/assessdepstub/R"
printf 'Package: assessdepstub\nTitle: Stub\nVersion: 0.0.1\nAuthors@R: person("Assess", "Fixture", role = c("aut", "cre"), email = "assess@example.org")\nDescription: A stub dependency.\nLicense: GPL-3\n' > "$tmp/depsrc/assessdepstub/DESCRIPTION"
printf 'export(stub)\n' > "$tmp/depsrc/assessdepstub/NAMESPACE"
printf 'stub <- function() 1\n' > "$tmp/depsrc/assessdepstub/R/stub.R"
R CMD INSTALL --no-docs --library="$tmp/deplib" "$tmp/depsrc/assessdepstub" > "$tmp/depinstall.out" 2>&1 || { cat "$tmp/depinstall.out" >&2; exit 1; }
fixture "$tmp/rlibs"
# R CMD check shows tests only the declared dependencies, so the stub is declared in Suggests.
sed 's/^Suggests: testthat, numDeriv$/Suggests: testthat, numDeriv, assessdepstub/' "$tmp/rlibs/DESCRIPTION" > "$tmp/rlibs/DESCRIPTION.new"
mv "$tmp/rlibs/DESCRIPTION.new" "$tmp/rlibs/DESCRIPTION"
(cd "$tmp/rlibs" && git add -A && git -c user.name=fixture -c user.email=fixture@example.org commit -q -m "declare the stub")
cat >> "$tmp/rlibs/tests/testthat/test-one.R" <<'R'
test_that("a package from the caller's R_LIBS is visible", {
  expect_true(requireNamespace("assessdepstub", quietly = TRUE))
})
R
status=0
R_LIBS="$tmp/deplib"
export R_LIBS
run_assess "$tmp/rlibs" "$tmp/rlibs.out" --offline --skip-suggests-only || status=$?
unset R_LIBS
[ "$status" -eq 0 ] || { echo "a dependency from the caller's R_LIBS should be found, got $status" >&2; cat "$tmp/rlibs.out" >&2; exit 1; }
require_text 'locale-emul +OK' "$tmp/rlibs.out"

# 7. Usage and setup errors exit 2.
status=0
run_assess "$tmp/clean" "$tmp/usage.out" --nonsense || status=$?
[ "$status" -eq 2 ] || { echo "bad flag should exit 2, got $status" >&2; exit 1; }
mkdir -p "$tmp/empty/scripts"
cp "$scripts/assess.sh" "$scripts/emulate-locale.R" "$tmp/empty/scripts/"
status=0
run_assess "$tmp/empty" "$tmp/empty.out" --offline || status=$?
[ "$status" -eq 2 ] || { echo "missing DESCRIPTION should exit 2, got $status" >&2; cat "$tmp/empty.out" >&2; exit 1; }

echo "test-assess: all cases passed"
