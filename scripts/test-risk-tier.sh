#!/bin/sh
set -eu
root=$PWD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.name fixture
git config user.email fixture
mkdir -p tests/sim R
cp "$root"/tests/sim/risk-*.R tests/sim/
printf '%s\n' R/a.R R/b.R > tests/sim/risk-files.txt
echo x > R/a.R
git add .
git commit -qm base
BASE_SHA=$(git rev-parse HEAD)
git update-ref refs/remotes/origin/dev "$BASE_SHA"
git update-ref refs/remotes/origin/main "$BASE_SHA"
export BASE_SHA BASE_REF=dev HEAD_REF=dev HEAD_REPO_ID=7 BASE_REPO_ID=7 RUNNER_TEMP="$tmp" PR_BODY=''
run() { sh "$root/scripts/risk-tier.sh"; }
reject() {
  if run >out 2>&1; then echo "unexpected green: $1"; exit 1; fi
  grep -F "$1" out >/dev/null || { cat out; exit 1; }
}
for path in renamed R/b.R R/a.R; do
  git read-tree "$BASE_SHA"
  git update-index --force-remove R/a.R
  git update-index --add --cacheinfo 100644 "$(git rev-parse "$BASE_SHA:R/a.R")" "$path"
  tree=$(git write-tree)
  HEAD_SHA=$(git commit-tree "$tree" -p "$BASE_SHA" -m change)
  export HEAD_SHA
  git update-ref HEAD "$(git commit-tree "$tree" -p "$BASE_SHA" -p "$HEAD_SHA" -m merge)"
  if [ "$path" = R/a.R ]; then run; continue; fi
  reject 'HIGH risk'
  (BASE_REF=main run)
  (BASE_REF=main HEAD_REPO_ID=9 reject 'HIGH risk')
  (PR_BODY="$(printf '%s\n' '- [x] 1.' '- [x] 2.' '- [x] 3.' '- [x] 4.' '- [x] 5.' '- [x] 6.' '- [x] 7.')" run)
  (HEAD_SHA=$BASE_SHA reject 'unexpected merge parents')
  (BASE_SHA=$HEAD_SHA reject 'Stale base')
done
# Dropping a path from the proposed manifest cannot hide an edit to it.
echo R/b.R > tests/sim/risk-files.txt
echo changed > R/a.R
git add tests/sim/risk-files.txt R/a.R
tree=$(git write-tree)
HEAD_SHA=$(git commit-tree "$tree" -p "$BASE_SHA" -m dropped)
git update-ref HEAD "$(git commit-tree "$tree" -p "$BASE_SHA" -p "$HEAD_SHA" -m merge)"
reject 'HIGH risk'
advanced=$(git commit-tree "$tree" -p "$BASE_SHA" -m advanced)
git update-ref refs/remotes/origin/dev "$advanced"
reject 'HIGH risk'
git update-ref refs/remotes/origin/dev "$(git commit-tree "$tree" -m unrelated)"
reject 'Stale base'
echo "Risk workflow fixtures passed"
