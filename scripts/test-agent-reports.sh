#!/bin/sh
set -eu
checker="$PWD/scripts/check-agent-reports.R"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.email fixture
git config user.name fixture
commit() { git add -A && git commit -qm fixture --allow-empty; }
mkdir R
echo '_agents_workspace/' > .gitignore
printf "%s\n" "#' Original" "f <- function() 1" > R/a.R
commit
base=$(git rev-parse HEAD)
dir=_agents_workspace/t
mkdir -p "$dir"
report() {
  { if [ "$1" = gates ]; then printf '%s\n' 'Mode: final' 'Tier: 2' 'Tier triggers: fixture'; fi
    echo "Source: $2"
    echo 'Verdict: PASS'
  } > "$dir/$1.md"
}
for stage in implementer qa docs gates; do report "$stage" "$base"; done
run() { Rscript --vanilla "$checker" t "${1:-implementation}" yes "$(git rev-parse HEAD)"; }
reject() {
  if msg=$(run 2>&1); then echo "unexpected pass: $1"; exit 1; fi
  echo "$msg" | grep -F "$1" >/dev/null || { echo "$msg"; exit 1; }
}
run
run docs-only
echo 'Verdict: PASS' >> "$dir/qa.md"
reject "qa: invalid verdict"
echo 'Verdict: PASS' > "$dir/qa.md"
reject "qa: invalid source"
report qa "$base"
sed 's/final/pre-docs/' "$dir/gates.md" > "$dir/bad"
mv "$dir/bad" "$dir/gates.md"
reject "gates: final mode"
report gates "$base"
touch dirty
reject 'dirty tree'
mv dirty "$dir/"
commit
reject "docs: exact HEAD"
report docs "$(git rev-parse HEAD)"
reject "gates: exact HEAD"
report gates "$(git rev-parse HEAD)"
run
other=$(git commit-tree 'HEAD^{tree}' -m other)
report qa "$other"
reject "qa: Git failed"
report qa "$base"
echo x > R/a.R
commit
reject "qa: QA inputs changed"
git revert --no-edit HEAD >/dev/null
reject "docs: exact HEAD"
printf "%s\n" "#' Revised prose" "f <- function() 1" > R/a.R
commit
report docs "$(git rev-parse HEAD)"
report gates "$(git rev-parse HEAD)"
run
# Only in-place text edits to the non-executable guide preserve QA.
reject_qa() { commit; reject 'qa: QA inputs changed'; }
readme=scripts/README.md
mkdir -p scripts
echo '#!/bin/sh' > scripts/run-tool
chmod +x scripts/run-tool
commit
report qa "$(git rev-parse HEAD)"
echo one > "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
echo two >> "$readme"
commit
reject 'docs: exact HEAD'
report docs "$(git rev-parse HEAD)"
reject 'gates: exact HEAD'
report gates "$(git rev-parse HEAD)"
run
for other in scripts/A.sh scripts/run-tool scripts/z.sh DESCRIPTION; do
  echo "$other" >> "$readme"
  echo x >> "$other"
  reject_qa
  git revert --no-edit HEAD >/dev/null
done
for other in scripts/sub/README.md scripts/README.md.orig scripts/README.txt; do
  mkdir -p "$(dirname "$other")"
  echo x > "$other"
  reject_qa
  git revert --no-edit HEAD >/dev/null
done
# The guide must be whole-blob text at both ends. git numstat misses a NUL after byte 9000 and any NUL
# when diff is forced as text, so the checker reads the blobs themselves.
bad_blob() {
  case "$1" in
    late) printf '%09000d\000nul\n' 0 > "$readme" ;;
    lead) printf '\000leading\n' > "$readme" ;;
    utf8) printf 'bad\377utf8\n' > "$readme" ;;
  esac
  if [ "$2" = forced ]; then echo "$readme diff" > .gitattributes; fi
}
for attr in plain forced; do
  for kind in late lead utf8; do
    bad_blob "$kind" "$attr"
    reject_qa
    report qa "$(git rev-parse HEAD)"
    echo restored > "$readme"
    reject_qa
    report qa "$(git rev-parse HEAD)"
  done
done
chmod +x "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
echo executable >> "$readme"
reject_qa
chmod -x "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
git rm -q "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
echo again > "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
git mv "$readme" scripts/OLD.md
reject_qa
git mv scripts/OLD.md "$readme"
commit
report qa "$(git rev-parse HEAD)"
rm "$readme"
ln -s target "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"
ln -sf other "$readme"
reject_qa
rm "$readme"
echo regular > "$readme"
reject_qa
report qa "$(git rev-parse HEAD)"

for path in tests/helper.R scripts/run.sh man/example.Rd .Renviron .github/actions/a.yml; do
  mkdir -p "$(dirname "$path")"
  echo x > "$path"
  commit
  reject 'qa: QA inputs changed'
  report qa "$(git rev-parse HEAD)"
done
for tag in examples importFrom evalRd; do
  printf "%s\n" "#' @$tag" "#' Before" "f <- function() 1" > R/a.R
  commit
  report qa "$(git rev-parse HEAD)"
  printf "%s\n" "#' @$tag" "#' After" "f <- function() 1" > R/a.R
  commit
  reject 'qa: QA inputs changed'
done
report qa "$(git rev-parse HEAD)"
chmod +x R/a.R
commit
reject 'qa: QA inputs changed'
report qa "$(git rev-parse HEAD)"
mv R/a.R elsewhere
commit
reject 'qa: QA inputs changed'

# Tier rule. A gates report of an implementation run needs one Tier line and one Tier triggers line, and
# Tier: 1 is refused when a path or content trigger is recomputed from the diff against origin/dev.
tier=$tmp/tier
mkdir "$tier"
cd "$tier"
git init -q
git config user.email fixture
git config user.name fixture
mkdir -p R tests/sim tests/testthat planning/specs
echo '_agents_workspace/' > .gitignore
echo 'R/fit-risky.R' > tests/sim/risk-files.txt
echo 'f <- function(x) 1' > R/a.R
echo 'Package: x' > DESCRIPTION
echo '# news' > NEWS.md
commit
git update-ref refs/remotes/origin/dev HEAD
tbase=$(git rev-parse HEAD)
mkdir -p "$dir"
tier_reset() { git reset -q --hard "$tbase"; }
# A neutral commit on top of the base: the diff is not empty and carries no trigger.
tier_neutral() { tier_reset; echo "neutral" >> NEWS.md; commit; }
tier_reports() {
  tip=$(git rev-parse HEAD)
  for stage in implementer qa; do printf 'Source: %s\nVerdict: PASS\n' "$tip" > "$dir/$stage.md"; done
  { echo 'Mode: final'; if [ "$#" -gt 0 ]; then printf '%s\n' "$@"; fi
    printf 'Source: %s\nVerdict: PASS\n' "$tip"; } > "$dir/gates.md"
}
tier_run() { Rscript --vanilla "$checker" t "$1" "$2" "$(git rev-parse HEAD)"; }
tier_ok() {
  tier_reports "$@"
  if ! msg=$(tier_run implementation no 2>&1); then echo "unexpected failure: $*"; echo "$msg"; exit 1; fi
}
tier_reject() {
  want=$1
  shift
  tier_reports "$@"
  if msg=$(tier_run implementation no 2>&1); then echo "unexpected pass: $want ($*)"; exit 1; fi
  echo "$msg" | grep -F "$want" >/dev/null || { echo "$want"; echo "$msg"; exit 1; }
}
t1='Tier: 1'
tt='Tier triggers: none, base origin/dev'
tier_neutral
tier_ok "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: anything'
# Malformed or missing tier lines.
tier_reject 'gates: invalid tier'
tier_reject 'gates: invalid tier' "$tt"
for bad in 'Tier: 3' 'Tier: one' 'tier: 1' ' Tier: 1' 'Tier: 1 ' 'Tier: 1 or 2' 'Tier:' 'Tier: 12'; do
  tier_reject 'gates: invalid tier' "$bad" "$tt"
done
tier_reject 'gates: invalid tier' 'Tier: 1' 'Tier: 1' "$tt"
tier_reject 'gates: invalid tier' 'Tier: 1' 'Tier: 2' "$tt"
tier_reject 'gates: invalid tier triggers' "$t1"
tier_reject 'gates: invalid tier triggers' "$t1" 'Tier triggers:'
tier_reject 'gates: invalid tier triggers' "$t1" "$tt" 'Tier triggers: again'
# A docs-only run needs the same tier lines, and its Tier: 1 is rechecked in the same way.
docs_reports() {
  tier_reports "$@"
  printf 'Source: %s\nVerdict: PASS\n' "$(git rev-parse HEAD)" > "$dir/docs.md"
}
docs_ok() {
  docs_reports "$@"
  if ! msg=$(tier_run docs-only yes 2>&1); then echo "unexpected docs-only failure: $*"; echo "$msg"; exit 1; fi
}
docs_reject() {
  want=$1
  shift
  docs_reports "$@"
  if msg=$(tier_run docs-only yes 2>&1); then echo "unexpected docs-only pass: $want ($*)"; exit 1; fi
  echo "$msg" | grep -F "$want" >/dev/null || { echo "$want"; echo "$msg"; exit 1; }
}
docs_ok "$t1" "$tt"
docs_reject 'gates: invalid tier'
docs_reject 'gates: invalid tier triggers' "$t1"
tier_reset
echo "#' help" > R/sem-foo.R
commit
docs_reject 'Tier: 1 conflicts with trigger path R/sem-foo.R' "$t1" "$tt"
docs_ok 'Tier: 2' 'Tier triggers: path R/sem-foo.R'
tier_neutral
# Path triggers: each one refuses Tier: 1, names the path, and passes under Tier: 2.
for path in R/sem-foo.R R/classes-x.R tests/sim/gates.csv DESCRIPTION NAMESPACE tests/testthat.R \
  tests/testthat/local-only-tests.txt tests/testthat/helper-a.R tests/testthat/helpers.R \
  tests/testthat/setup-x.R planning/specs/CRITERIA-a.csv R/fit-risky.R; do
  tier_reset
  mkdir -p "$(dirname "$path")"
  echo "changed" >> "$path"
  commit
  tier_reject 'Tier: 1 conflicts with trigger' "$t1" "$tt"
  tier_reject "$path" "$t1" "$tt"
  tier_ok 'Tier: 2' 'Tier triggers: path'
done
# A release bump (the Version and Date lines of DESCRIPTION) is not a trigger. Any other change to the file still is.
desc() { printf 'Package: x\nVersion: %s\nDate: %s\nImports: %s\n' "$1" "$2" "$3" > DESCRIPTION; }
tier_reset
desc 0.1.0.9000 2026-01-01 a
commit
git update-ref refs/remotes/origin/dev HEAD
dbase=$(git rev-parse HEAD)
bump() { git reset -q --hard "$dbase"; }
desc 0.1.1 2026-01-01 a
commit
tier_ok "$t1" "$tt"
desc 0.1.1 2026-02-02 a
commit
tier_ok "$t1" "$tt"
for plant in deps added removed garbage twice mode sem nodate; do
  bump
  desc 0.1.1 2026-01-01 a
  case "$plant" in
    deps) desc 0.1.1 2026-01-01 b ;;
    added) echo 'Suggests: z' >> DESCRIPTION ;;
    removed) sed '/^Imports/d' DESCRIPTION > d && mv d DESCRIPTION ;;
    garbage) desc '0.1.1 (dev)' 2026-01-01 a ;;
    twice) echo 'Version: 0.1.2' >> DESCRIPTION ;;
    nodate) sed 's/^Date:.*/Date/' DESCRIPTION > d && mv d DESCRIPTION ;;
    mode) chmod +x DESCRIPTION ;;
    sem) echo changed > R/sem-foo.R ;;
  esac
  commit
  tier_reject 'Tier: 1 conflicts with trigger' "$t1" "$tt"
done
git update-ref refs/remotes/origin/dev "$tbase"
# A risk file listed only in the head revision of the list is caught (the list itself is under tests/sim/).
tier_reset
echo 'R/fit-new.R' >> tests/sim/risk-files.txt
echo changed > R/fit-new.R
commit
tier_reject 'Tier: 1 conflicts with trigger' "$t1" "$tt"
# Either revision of the list counts, each on its own. Editing the list trips the tests/sim/ path rule whatever it
# says, so the check is on the file named: the head-only entry is named as a risk file, not just the list.
tier_reject 'path R/fit-new.R' "$t1" "$tt"
# A risk file the head revision drops from the list, in the same change that edits it, is still caught through the
# base revision (a PR cannot unlist a file and change it in one step).
tier_reset
: > tests/sim/risk-files.txt
echo changed > R/fit-risky.R
commit
tier_reject 'path R/fit-risky.R' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: path'
# Content triggers in R/: a condition name or a class definition.
for line in 'stop(.cond("medfit_error_new"))' 'warning(.cond("medfit_warning_new"))' 'message(.cond("medfit_message_new"))' \
  'K <- S7::new_class("K")'; do
  tier_reset
  echo "$line" > R/b.R
  commit
  tier_reject 'Tier: 1 conflicts with trigger' "$t1" "$tt"
  tier_reject 'content R/b.R' "$t1" "$tt"
  tier_ok 'Tier: 2' 'Tier triggers: content'
done
# An empty diff (a run after merge, where the merge base is the source itself, or a net-zero branch) is never
# tier 1: the diff carries no evidence, so the full suite runs.
tier_reset
tier_reject 'Tier: 1 conflicts with trigger empty diff' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: empty diff'
echo 'f <- function(x) 3' > R/a.R
commit
tier_ok "$t1" "$tt"
git revert --no-edit HEAD >/dev/null
tier_reject 'Tier: 1 conflicts with trigger empty diff' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: empty diff'
# A content trigger hidden by a -diff attribute is still found (git -G skips files it treats as binary without
# --text).
tier_reset
echo 'R/b.R -diff' > .gitattributes
echo 'stop(.cond("medfit_error_hidden"))' > R/b.R
commit
tier_reject 'content R/b.R' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: content'
# Changes that carry no trigger keep Tier: 1: docs, a plain R edit, a test file naming a condition, snapshots.
tier_reset
mkdir -p R tests/testthat
echo 'f <- function(x) 2' > R/a.R
echo '# more news' >> NEWS.md
echo 'plain' > README.md
echo 'expect_error(x, class = "medfit_error_old")' > tests/testthat/test-gate-coverage.R
mkdir -p tests/testthat/_snaps
echo snap > tests/testthat/_snaps/x.md
commit
tier_ok "$t1" "$tt"
# A path git must quote cannot be matched reliably, so it counts as a trigger.
tier_reset
mkdir -p tests/testthat
printf 'x\n' > 'tests/testthat/we"ird.txt'
commit
tier_reject 'Tier: 1 conflicts with trigger' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: quoted path'
tier_reset
# A git error while recomputing counts as a trigger.
git update-ref -d refs/remotes/origin/dev
tier_reject 'Tier: 1 but the triggers could not be recomputed' "$t1" "$tt"
tier_ok 'Tier: 2' 'Tier triggers: no base'
git update-ref refs/remotes/origin/dev "$tbase"
tier_neutral
tier_ok "$t1" "$tt"
echo 'Tier fixtures passed'
echo 'Report fixtures passed'
