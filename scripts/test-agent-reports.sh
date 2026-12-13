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
  { if [ "$1" = gates ]; then echo 'Mode: final'; fi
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
echo 'Report fixtures passed'
