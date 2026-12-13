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
other=$(git commit-tree HEAD^{tree} -m other)
report qa "$other"
reject "qa: Git failed"
report qa "$base"
echo x > R/a.R
commit
reject "qa: QA inputs changed"
git revert --no-edit HEAD >/dev/null
reject "docs: exact HEAD"
echo 'Report fixtures passed'
