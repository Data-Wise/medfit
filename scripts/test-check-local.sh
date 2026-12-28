#!/bin/sh
# Exercise the local gate from disposable checkouts with a tiny testthat package.
set -eu
unset TESTTHAT_PARALLEL

scripts=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fixture() {
  mkdir -p "$1/scripts" "$1/tests/testthat"
  cp "$scripts/check-local.sh" "$1/scripts/"
  if [ -f "$scripts/check-local-tests.R" ]; then
    cp "$scripts/check-local-tests.R" "$1/scripts/"
  fi
  cat > "$1/DESCRIPTION" <<'DESCRIPTION'
Package: medfitgatetest
Title: Local Gate Test Fixture
Version: 0.0.1
Authors@R: person("Gate", "Fixture", role = c("aut", "cre"), email = "gate@example.org")
Description: A fixture with ordinary and extended tests.
License: MIT
Suggests: testthat
Config/testthat/edition: 3
DESCRIPTION
  touch "$1/NAMESPACE"
  cat > "$1/tests/testthat/test-basic.R" <<'R'
test_that("ordinary tests run", expect_true(TRUE))
test_that("extended tests run off CRAN", {
  skip_on_cran()
  expect_true(TRUE)
})
R
  cat > "$1/tests/testthat/test-other.R" <<'R'
test_that("a second file runs", expect_equal(1 + 1, 2))
R
}

run() {
  dir=$1
  shift
  cd "$dir"
  TMPDIR="$tmp" sh scripts/check-local.sh "$@"
}

log_path() {
  sed -n 's/^check-local: .* log: //p' "$1"
}

require_text() {
  if ! grep -Eq "$1" "$2"; then
    printf 'Expected %s in %s\n' "$1" "$2" >&2
    cat "$2" >&2
    exit 1
  fi
}

fixture "$tmp/one"
fixture "$tmp/two"
(run "$tmp/one" --tests-only) > "$tmp/out1" 2>&1 &
first=$!
(run "$tmp/two" --tests-only) > "$tmp/out2" 2>&1 &
second=$!
wait "$first"
wait "$second"
log1=$(log_path "$tmp/out1")
log2=$(log_path "$tmp/out2")
if [ "$log1" = "$log2" ]; then
  echo "Concurrent local gates wrote to the same log: $log1" >&2
  exit 1
fi
(
  cd "$tmp/two"
  NOT_CRAN=false Rscript - <<'R'
    result <- as.data.frame(devtools::test(reporter = "silent", stop_on_failure = TRUE))
    for (file in unique(result$file)) cat(file, "\n", sep = "")
    cat(sprintf(
      "test_totals files=%d blocks=%d passed=%d failed=%d errors=%d warnings=%d skipped=%d\n",
      length(unique(result$file)), nrow(result), sum(result$passed), sum(result$failed),
      sum(result$error), sum(result$warning), sum(result$skipped)
    ))
R
) > "$tmp/baseline"
for log in "$log1" "$log2"; do
  require_text 'source_state=unknown' "$log"
  require_text '^source_end commit=unknown tree=unknown source_state=unknown source_eligible=no$' "$log"
  require_text 'NOT_CRAN=false' "$log"
  require_text 'test_setup .*seconds=' "$log"
  require_text 'test_file start .*test-basic.R' "$log"
  require_text 'test_file finish .*test-other.R.*seconds=[0-9.]+ user_seconds=[0-9.]+ system_seconds=[0-9.]+$' "$log"
  sed -n 's/^test_file start file="\(.*\)"$/\1/p; /^test_totals /p' "$log" > "$tmp/observed"
  diff -u "$tmp/baseline" "$tmp/observed"
  require_text 'run finish .*status=passed exit=0' "$log"
done

fixture "$tmp/clean"
echo initial > "$tmp/clean/source-marker"
cat >> "$tmp/clean/tests/testthat/test-other.R" <<'R'
fixture_change_target <- Sys.getenv("FIXTURE_CHANGE_TARGET")
if (nzchar(fixture_change_target)) writeLines("changed", fixture_change_target)
R
git -C "$tmp/clean" -c init.defaultBranch=fixture init -q
git -C "$tmp/clean" add DESCRIPTION NAMESPACE scripts source-marker tests
git -C "$tmp/clean" -c user.name='Gate Fixture' -c user.email=gate@example.org commit -qm 'test: add local gate fixture'
(run "$tmp/clean" --tests-only) > "$tmp/out-clean" 2>&1
log=$(log_path "$tmp/out-clean")
require_text '^commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=clean$' "$log"
require_text '^source_end commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=clean source_eligible=yes$' "$log"
require_text 'run finish .*status=passed exit=0' "$log"

(cd "$tmp/clean" && sh "$tmp/one/scripts/check-local.sh" --tests-only) > "$tmp/out-external-runner" 2>&1
log=$(log_path "$tmp/out-external-runner")
require_text '^commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=clean$' "$log"
require_text '^source_end commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=clean source_eligible=no$' "$log"
require_text 'run finish .*status=passed exit=0' "$log"

(FIXTURE_CHANGE_TARGET="$tmp/clean/source-marker" run "$tmp/clean" --tests-only) > "$tmp/out-changed" 2>&1
log=$(log_path "$tmp/out-changed")
require_text '^commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=clean$' "$log"
require_text '^source_end commit=[0-9a-f]+ tree=[0-9a-f]+ source_state=dirty source_eligible=no$' "$log"
require_text 'run finish .*status=passed exit=0' "$log"

fixture "$tmp/manifest"
cat > "$tmp/manifest/tests/testthat/helper-local-only.R" <<'R'
skip_unless_local <- function() {
  testthat::skip_on_cran()
  testthat::skip_on_ci()
  invisible(TRUE)
}
R
cat > "$tmp/manifest/tests/testthat/test-heavy.R" <<'R'
skip_unless_local()
test_that("heavy snapshot is checked in full mode", expect_snapshot(print(2)))
R
cat > "$tmp/manifest/tests/testthat/test-heavy-extra.R" <<'R'
test_that("an unlisted sibling with a shared prefix runs", expect_true(TRUE))
R
echo 'if (FALSE) {
skip_unless_local()
}' >> "$tmp/manifest/tests/testthat/test-other.R"
printf '%s\n' '# Fixture manifest' 'test-heavy.R   # listed, skips itself' \
  'test-ghost.R   # stale: the file is gone' 'test-other.R   # stale: the file no longer skips itself' \
  > "$tmp/manifest/tests/testthat/local-only-tests.txt"
mkdir -p "$tmp/manifest/tests/testthat/_snaps"
printf '%s\n' '# heavy snapshot is checked in full mode' '' '    Code' '      print(2)' '    Output' '      [1] 99' '' \
  > "$tmp/manifest/tests/testthat/_snaps/heavy.md"
cp "$tmp/manifest/tests/testthat/_snaps/heavy.md" "$tmp/heavy-snap.orig"
cp -R "$tmp/manifest" "$tmp/ci-full"
(CI=true run "$tmp/manifest" --tests-only) > "$tmp/out-manifest" 2>&1
log=$(log_path "$tmp/out-manifest")
require_text 'NOT_CRAN=false' "$log"
require_text '^CI_cleared=no$' "$log"
cmp "$tmp/heavy-snap.orig" "$tmp/manifest/tests/testthat/_snaps/heavy.md"
require_text '^test_quick_excluded files=1$' "$log"
require_text 'test_file start file="test-heavy-extra.R"' "$log"
require_text 'test_file start file="test-other.R"' "$log"
require_text 'test_totals files=3 blocks=4 passed=3 failed=0 errors=0 warnings=0 skipped=1' "$log"
require_text 'run finish .*status=passed exit=0' "$log"
if grep -q 'file="test-heavy.R"' "$log"; then
  echo 'Quick mode ran a manifest file instead of excluding it' >&2
  exit 1
fi
# A hosted full run must stop before testthat can remove the skipped snapshot.
rc=0
(GITHUB_ACTIONS=true CI=true run "$tmp/ci-full" --full-tests) > "$tmp/out-hosted" 2>&1 || rc=$?
[ "$rc" -eq 2 ]
require_text 'outside hosted CI' "$tmp/out-hosted"
cmp "$tmp/heavy-snap.orig" "$tmp/ci-full/tests/testthat/_snaps/heavy.md"
# A hosted marker alone (CI unset) must also stop the run, before a temp dir is allocated.
runs_before=$(find "$tmp" -type d -name "medfitgatetest-check-local.*" | wc -l)
rc=0
(unset CI; GITHUB_ACTIONS=true run "$tmp/ci-full" --full-tests) > "$tmp/out-hosted-noci" 2>&1 || rc=$?
[ "$rc" -eq 2 ]
require_text 'outside hosted CI' "$tmp/out-hosted-noci"
runs_after=$(find "$tmp" -type d -name "medfitgatetest-check-local.*" | wc -l)
[ "$runs_before" -eq "$runs_after" ]
cmp "$tmp/heavy-snap.orig" "$tmp/ci-full/tests/testthat/_snaps/heavy.md"

# Simulate a local agent shell, including when this fixture runs on a host.
unset GITHUB_ACTIONS GITLAB_CI CIRCLECI TRAVIS BUILDKITE APPVEYOR
sed 's/\[1\] 99/[1] 2/' "$tmp/heavy-snap.orig" > "$tmp/heavy-snap.good"
cp "$tmp/heavy-snap.good" "$tmp/ci-full/tests/testthat/_snaps/heavy.md"
if ! (export CI=true; run "$tmp/ci-full" --full-tests) > "$tmp/out-ci-full" 2>&1; then
  cat "$(log_path "$tmp/out-ci-full")" >&2
  echo 'Full mode failed under an inherited CI=true' >&2
  exit 1
fi
log=$(log_path "$tmp/out-ci-full")
require_text '^CI_cleared=yes$' "$log"
require_text '^CI_inherited=yes$' "$log"
if grep -q 'CI=true' "$log"; then
  echo 'The raw CI value was logged' >&2
  exit 1
fi
require_text '^test_quick_excluded files=0$' "$log"
require_text 'test_file start file="test-heavy.R"' "$log"
require_text 'test_totals files=4 .* failed=0 errors=0 warnings=0 skipped=0' "$log"
require_text 'run finish .*status=passed exit=0' "$log"
cmp "$tmp/heavy-snap.good" "$tmp/ci-full/tests/testthat/_snaps/heavy.md"

# --exclude-local-only: a NOT_CRAN=true run that leaves the guarded local-only files to check-local-full.sh.
if ! (unset CI; run "$tmp/ci-full" --full-tests --exclude-local-only) > "$tmp/out-excl" 2>&1; then
  cat "$(log_path "$tmp/out-excl")" >&2
  echo 'Full mode with --exclude-local-only failed' >&2
  exit 1
fi
log=$(log_path "$tmp/out-excl")
require_text 'NOT_CRAN=true' "$log"
require_text '^exclude_local_only=yes$' "$log"
require_text '^test_quick_excluded files=1$' "$log"
require_text 'test_file start file="test-heavy-extra.R"' "$log"
require_text 'test_totals files=3 ' "$log"
require_text 'run finish .*status=passed exit=0' "$log"
if grep -q 'file="test-heavy.R"' "$log"; then
  echo '--exclude-local-only ran a local-only file' >&2
  exit 1
fi
cmp "$tmp/heavy-snap.good" "$tmp/ci-full/tests/testthat/_snaps/heavy.md"
# An inherited MEDFIT_EXCLUDE_LOCAL_ONLY must not leak into a plain full run.
(unset CI; MEDFIT_EXCLUDE_LOCAL_ONLY=1 run "$tmp/ci-full" --full-tests) > "$tmp/out-noleak" 2>&1
log=$(log_path "$tmp/out-noleak")
require_text '^exclude_local_only=no$' "$log"
require_text '^test_quick_excluded files=0$' "$log"

# testthat passes a new snapshot outside CI: a full run in a Git checkout must fail on it, before and after a rerun.
cp -R "$tmp/ci-full" "$tmp/new-snap"
git -C "$tmp/new-snap" -c init.defaultBranch=fixture init -q
git -C "$tmp/new-snap" add .
git -C "$tmp/new-snap" -c user.name='Gate Fixture' -c user.email=gate@example.org commit -qm 'test: snapshots'
if ! (unset CI; run "$tmp/new-snap" --full-tests) > "$tmp/out-snap-ok" 2>&1; then
  cat "$(log_path "$tmp/out-snap-ok")" >&2
  echo 'Full mode refused committed snapshots' >&2
  exit 1
fi
echo 'test_that("a new snapshot", expect_snapshot(print(3)))' >> "$tmp/new-snap/tests/testthat/test-heavy-extra.R"
for pass in first second hidden; do
  if [ "$pass" = hidden ]; then echo '*.md' > "$tmp/new-snap/.git/info/exclude"; fi
  if (unset CI; run "$tmp/new-snap" --full-tests) > "$tmp/out-snap-$pass" 2>&1; then
    echo "Full mode accepted an uncommitted snapshot ($pass run)" >&2
    exit 1
  fi
  log=$(log_path "$tmp/out-snap-$pass")
  require_text 'test_totals .* failed=0 errors=0 ' "$log"
  require_text '_snaps/heavy-extra.md' "$log"
  require_text 'run finish .*status=failed exit=1' "$log"
done

# False, zero and empty markers are not hosted; with CI unset nothing is inherited or cleared.
if ! (unset CI; GITHUB_ACTIONS=false GITLAB_CI=0 CIRCLECI='' TRAVIS=False \
  run "$tmp/ci-full" --full-tests) > "$tmp/out-false-markers" 2>&1; then
  cat "$(log_path "$tmp/out-false-markers")" >&2
  echo 'Full mode refused false hosted markers' >&2
  exit 1
fi
log=$(log_path "$tmp/out-false-markers")
require_text '^CI_inherited=no$' "$log"
require_text '^CI_cleared=no$' "$log"
require_text 'run finish .*status=passed exit=0' "$log"

# A stale snapshot must still fail under the same inherited flag.
if (CI=true run "$tmp/manifest" --full-tests) > "$tmp/out-manifest-full" 2>&1; then
  echo 'Full mode accepted a planted snapshot failure' >&2
  exit 1
fi
cmp "$tmp/heavy-snap.orig" "$tmp/manifest/tests/testthat/_snaps/heavy.md"
log=$(log_path "$tmp/out-manifest-full")
require_text 'NOT_CRAN=true' "$log"
require_text '^test_quick_excluded files=0$' "$log"
require_text 'test_file start file="test-heavy.R"' "$log"
require_text 'test_totals files=4 .* failed=1 ' "$log"
require_text 'run finish .*status=failed exit=1' "$log"

# The stale snapshot also fails with no CI variable and false markers (nothing to clear).
if (unset CI; GITHUB_ACTIONS=false run "$tmp/manifest" --full-tests) > "$tmp/out-manifest-noci" 2>&1; then
  echo 'Full mode accepted a planted snapshot failure without CI set' >&2
  exit 1
fi
cmp "$tmp/heavy-snap.orig" "$tmp/manifest/tests/testthat/_snaps/heavy.md"
log=$(log_path "$tmp/out-manifest-noci")
require_text '^CI_inherited=no$' "$log"
require_text '^CI_cleared=no$' "$log"
require_text 'test_totals files=4 .* failed=1 ' "$log"
require_text 'run finish .*status=failed exit=1' "$log"

# Stem collisions: the excluded count is files, and a stem shared with a live file excludes nothing.
fixture "$tmp/collide"
cp "$tmp/manifest/tests/testthat/helper-local-only.R" "$tmp/collide/tests/testthat/"
for f in test-dup.R test_dup.R test-shared.R; do
  printf '%s\n' 'skip_unless_local()' 'test_that("listed collision file", expect_true(TRUE))' \
    > "$tmp/collide/tests/testthat/$f"
done
printf '%s\n' 'test_that("a live file shares the stem of a listed one", expect_true(TRUE))' \
  > "$tmp/collide/tests/testthat/test_shared.R"
printf '%s\n' 'test-dup.R' 'test_dup.R' 'test-shared.R' > "$tmp/collide/tests/testthat/local-only-tests.txt"
(unset CI; run "$tmp/collide" --tests-only) > "$tmp/out-collide" 2>&1
log=$(log_path "$tmp/out-collide")
require_text '^test_quick_excluded files=2$' "$log"
for f in test-shared.R test_shared.R test-basic.R test-other.R; do
  require_text "test_file start file=\"$f\"" "$log"
done
for f in test-dup.R test_dup.R; do
  if grep -q "file=\"$f\"" "$log"; then
    echo "Quick mode ran $f instead of excluding it" >&2
    exit 1
  fi
done
require_text 'run finish .*status=passed exit=0' "$log"

fixture "$tmp/reporter-edit"
cat >> "$tmp/reporter-edit/tests/testthat/test-other.R" <<'R'
test_that("the reporter source can change while the suite runs", {
  cat("self\n", file = Sys.getenv("FIXTURE_REPORTER_PATH"), append = TRUE)
  expect_true(TRUE)
})
R
if ! (
  FIXTURE_REPORTER_PATH="$tmp/reporter-edit/scripts/check-local-tests.R" run "$tmp/reporter-edit" --tests-only
) > "$tmp/out-reporter-edit" 2>&1; then
  cat "$(log_path "$tmp/out-reporter-edit")" >&2
  exit 1
fi
log=$(log_path "$tmp/out-reporter-edit")
require_text 'test_totals files=2 blocks=4 passed=3 failed=0 errors=0 warnings=0 skipped=1' "$log"
require_text '^self$' "$tmp/reporter-edit/scripts/check-local-tests.R"
require_text 'run finish .*status=passed exit=0' "$log"

(run "$tmp/one" --full-tests) > "$tmp/out-full" 2>&1
log=$(log_path "$tmp/out-full")
require_text 'NOT_CRAN=true' "$log"
require_text 'test_totals files=2 blocks=3 passed=3 failed=0 errors=0 warnings=0 skipped=0' "$log"

echo 'options(Ncpus = 2L)' > "$tmp/parallel.Rprofile"
(TESTTHAT_PARALLEL=true R_PROFILE_USER="$tmp/parallel.Rprofile" run "$tmp/one" --full-tests) > "$tmp/out-parallel" 2>&1
log=$(log_path "$tmp/out-parallel")
require_text 'test_timing mode=parallel_requested file_wall_time=unavailable' "$log"
require_text 'test_file replay_finish .*test-basic.R' "$log"
require_text 'test_totals files=2 blocks=3 passed=3 failed=0 errors=0 warnings=0 skipped=0' "$log"
require_text 'run finish .*status=passed exit=0' "$log"
if grep -q '^test_file .*seconds=' "$log"; then
  echo 'Parallel file event playback was reported as wall time' >&2
  exit 1
fi

cat >> "$tmp/one/tests/testthat/test-basic.R" <<'R'
test_that("a test fails", expect_true(FALSE))
R
if (run "$tmp/one" --tests-only) > "$tmp/out-fail" 2>&1; then
  echo 'The runner accepted a failing test' >&2
  exit 1
fi
log=$(log_path "$tmp/out-fail")
require_text 'test_totals files=2 blocks=4 passed=2 failed=1 errors=0 warnings=0 skipped=1' "$log"
require_text 'run finish .*status=failed exit=1' "$log"

mkdir "$tmp/bin"
cat > "$tmp/bin/R" <<'SH'
#!/bin/sh
case "$*" in
  'CMD build --no-manual --no-build-vignettes '*) exit 37 ;;
  *) exit 38 ;;
esac
SH
chmod +x "$tmp/bin/R"
if (PATH="$tmp/bin:$PATH" run "$tmp/two") > "$tmp/out-build" 2>&1; then
  echo 'The runner accepted a failing build' >&2
  exit 1
fi
log=$(log_path "$tmp/out-build")
require_text 'phase build finish .*exit=37' "$log"
require_text 'run finish .*status=failed exit=1' "$log"

cat > "$tmp/bin/R" <<'SH'
#!/bin/sh
case "$*" in
  'CMD build --no-manual --no-build-vignettes '*) touch medfitgatetest_0.0.1.tar.gz ;;
  'CMD check --no-manual --ignore-vignettes --no-tests --output='*)
    mkdir medfitgatetest.Rcheck
    printf '%s\n' "${FIXTURE_CHECK_STATUS:-Status: OK}" > medfitgatetest.Rcheck/00check.log
    exit "${FIXTURE_CHECK_EXIT:-0}" ;;
  *) exit 38 ;;
esac
SH
(PATH="$tmp/bin:$PATH" run "$tmp/two") > "$tmp/out-pass" 2>&1
log=$(log_path "$tmp/out-pass")
require_text 'phase build finish .*exit=0' "$log"
require_text 'phase check finish .*exit=0' "$log"
require_text 'run finish .*status=passed exit=0' "$log"
if (FIXTURE_CHECK_EXIT=39 PATH="$tmp/bin:$PATH" run "$tmp/two") > "$tmp/out-check" 2>&1; then
  echo 'The runner accepted a nonzero check exit with a successful status line' >&2
  exit 1
fi
log=$(log_path "$tmp/out-check")
require_text 'phase check finish .*exit=39' "$log"
require_text 'run finish .*status=failed exit=1' "$log"
require_text '^Status: OK' "$(dirname "$log")/00check.log"

cat > "$tmp/bin/Rscript" <<'SH'
#!/bin/sh
echo test_subprocess_ready
exec sleep 30
SH
chmod +x "$tmp/bin/Rscript"
(
  cd "$tmp/two"
  PATH="$tmp/bin:$PATH" TMPDIR="$tmp" exec sh scripts/check-local.sh --tests-only
) > "$tmp/out-interrupt" 2>&1 &
runner=$!
log=''
for _ in 1 2 3 4 5; do
  log=$(log_path "$tmp/out-interrupt")
  if [ -n "$log" ] && grep -q test_subprocess_ready "$log"; then
    break
  fi
  sleep 1
done
require_text 'test_subprocess_ready' "$log"
kill -TERM "$runner"
status=0
wait "$runner" || status=$?
[ "$status" -eq 143 ]
require_text 'run finish .*status=incomplete exit=143' "$log"



# A real two-worker run over a tiny tracked suite, including a fallback and failure.
if command -v python3.12 >/dev/null 2>&1; then
  fixture "$tmp/workers"
  cp "$scripts/check-local-workers.py" "$tmp/workers/scripts/"
  printf 'test-other.R\n' > "$tmp/workers/tests/testthat/local-only-tests.txt"
  (
    cd "$tmp/workers"
    git init -q
    git add .
    git -c user.name=Fixture -c user.email=fixture -c commit.gpgsign=false commit -qm fixture
  )
  (run "$tmp/workers" --full-tests --two-workers) > "$tmp/out-workers" 2>&1
  if (GIT_WORK_TREE="$tmp/one" run "$tmp/workers" --full-tests --two-workers) > "$tmp/out-git-env" 2>&1; then
    echo "Two-worker mode must reject Git repository overrides" >&2
    exit 1
  fi
  require_text 'requires Git repository environment overrides to be unset' "$tmp/out-git-env"
  worker_log=$(log_path "$tmp/out-workers")
  require_text 'test_totals files=2 blocks=3 passed=3 failed=0 errors=0 warnings=0 skipped=0' "$worker_log"
  require_text 'phase parallel-tests finish .*exit=0' "$worker_log"
  require_text 'source_eligible=no' "$worker_log"
  git -C "$tmp/workers" config status.showUntrackedFiles no
  touch "$tmp/workers/dirty"
  (run "$tmp/workers" --full-tests --two-workers) > "$tmp/out-fallback" 2>&1
  fallback_log=$(log_path "$tmp/out-fallback")
  require_text 'phase parallel-tests finish .*exit=2' "$fallback_log"
  require_text 'phase tests finish .*exit=0' "$fallback_log"
  rm "$tmp/workers/dirty"
  git -C "$tmp/workers" update-index --skip-worktree tests/testthat/test-other.R
  if (run "$tmp/workers" --full-tests --two-workers) > "$tmp/out-sparse" 2>&1; then
    echo "Two-worker mode must reject a checkout with concealed tracked files" >&2
    exit 1
  fi
  sparse_log=$(log_path "$tmp/out-sparse")
  require_text 'requires a full checkout' "$sparse_log"
  require_text 'phase parallel-tests finish .*exit=1' "$sparse_log"
  git -C "$tmp/workers" update-index --no-skip-worktree tests/testthat/test-other.R
  printf 'test_that("worker failure", expect_true(FALSE))\n' >> "$tmp/workers/tests/testthat/test-basic.R"
  (
    cd "$tmp/workers"
    git add tests/testthat/test-basic.R
    git -c user.name=Fixture -c user.email=fixture -c commit.gpgsign=false commit -qm failure
  )
  if (run "$tmp/workers" --full-tests --two-workers) > "$tmp/out-worker-failure" 2>&1; then
    echo "A confirmed worker test failure must fail the run" >&2
    exit 1
  fi
  failure_log=$(log_path "$tmp/out-worker-failure")
  require_text 'phase parallel-tests finish .*exit=1' "$failure_log"
  if grep -q 'phase tests start' "$failure_log"; then
    echo "A worker test failure must not retry serially" >&2
    exit 1
  fi
fi

# check-release-local.sh against stub runners: exit codes, refusals and signal handling.
stubs() {
  mkdir -p "$1/scripts"
  cp "$scripts/check-release-local.sh" "$1/scripts/"
  cat > "$1/scripts/check-local.sh" <<'STUB'
#!/bin/sh
echo $$ > "$STUB_DIR/suite.pid"
sleep "${STUB_SUITE_SLEEP:-0}" &
echo $! > "$STUB_DIR/suite.child"
wait $!
exit "${STUB_SUITE_RC:-0}"
STUB
  cat > "$1/scripts/check-local-full.sh" <<'STUB'
#!/bin/sh
echo "$*" > "$STUB_DIR/tier.args"
if [ -n "${STUB_TIER_SNAP:-}" ]; then
  mkdir -p tests/testthat/_snaps
  echo new > tests/testthat/_snaps/new.md
fi
sleep "${STUB_TIER_SLEEP:-0}" &
echo $! > "$STUB_DIR/tier.child"
wait $!
exit "${STUB_TIER_RC:-0}"
STUB
  git -C "$1" -c init.defaultBranch=fixture init -q
  git -C "$1" add scripts
  git -C "$1" -c user.name='Gate Fixture' -c user.email=gate@example.org commit -qm 'test: stubs'
}
stubs "$tmp/rel"
STUB_DIR="$tmp/stub"
mkdir -p "$STUB_DIR"
export STUB_DIR
rm -f "$STUB_DIR/tier.args"
(cd "$tmp/rel" && TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-ok" 2>&1
require_text 'GREEN at' "$tmp/out-rel-ok"
require_text '.*--gates-wait-file .*suite.rc --gates-wait-pid [0-9]+ --suite-log .*suite.log' "$STUB_DIR/tier.args"
rc=0
(cd "$tmp/rel" && STUB_SUITE_RC=1 TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-red" 2>&1 || rc=$?
[ "$rc" -eq 1 ]
require_text 'RED \(suite exit 1, tier exit 0\)' "$tmp/out-rel-red"
rc=0
(cd "$tmp/rel" && STUB_TIER_RC=1 TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-red2" 2>&1 || rc=$?
[ "$rc" -eq 1 ]
require_text 'RED \(suite exit 0, tier exit 1\)' "$tmp/out-rel-red2"
rc=0
(cd "$tmp/rel" && STUB_TIER_SNAP=1 TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-snap" 2>&1 || rc=$?
[ "$rc" -eq 1 ]
require_text 'uncommitted snapshots' "$tmp/out-rel-snap"
rm -r "$tmp/rel/tests"
for flag in --tests-only --gates-only --dry-run; do
  rc=0
  (cd "$tmp/rel" && TMPDIR="$tmp" sh scripts/check-release-local.sh "$flag") > "$tmp/out-rel-partial" 2>&1 || rc=$?
  [ "$rc" -eq 2 ]
  require_text 'not release evidence' "$tmp/out-rel-partial"
done
# A dirty tree and an untracked file are both refused.
echo x >> "$tmp/rel/scripts/check-local.sh"
rc=0
(cd "$tmp/rel" && TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-dirty" 2>&1 || rc=$?
[ "$rc" -eq 2 ]
git -C "$tmp/rel" checkout -q -- scripts
touch "$tmp/rel/stray.R"
rc=0
(cd "$tmp/rel" && TMPDIR="$tmp" sh scripts/check-release-local.sh) > "$tmp/out-rel-untracked" 2>&1 || rc=$?
[ "$rc" -eq 2 ]
rm -f "$tmp/rel/stray.R"
# SIGTERM to the wrapper stops both jobs and the processes they started (the stubs each leave a sleeping child).
rm -f "$STUB_DIR/suite.pid" "$STUB_DIR/suite.child" "$STUB_DIR/tier.child"
(cd "$tmp/rel" && exec env STUB_SUITE_SLEEP=60 STUB_TIER_SLEEP=60 TMPDIR="$tmp" sh scripts/check-release-local.sh) \
  > "$tmp/out-rel-term" 2>&1 &
wrapper=$!
n=0
while { [ ! -s "$STUB_DIR/suite.child" ] || [ ! -s "$STUB_DIR/tier.child" ]; } && [ "$n" -lt 100 ]; do sleep 0.2; n=$((n + 1)); done
suite_pid=$(cat "$STUB_DIR/suite.pid")
suite_child=$(cat "$STUB_DIR/suite.child")
tier_child=$(cat "$STUB_DIR/tier.child")
kill -TERM "$wrapper"
wait "$wrapper" 2>/dev/null || :
sleep 1
left=''
for pid in $suite_pid $suite_child $tier_child; do
  if kill -0 "$pid" 2>/dev/null; then
    left="$left $pid"
    kill "$pid" 2>/dev/null || :
  fi
done
if [ -n "$left" ]; then
  echo "SIGTERM to check-release-local.sh left processes running:$left" >&2
  exit 1
fi
unset STUB_DIR
echo 'Local gate fixture checks passed'
