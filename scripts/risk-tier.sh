#!/bin/sh
# Run from a checkout of the PR merge ref. Never evaluate event text as shell.
set -eu
case "$BASE_REF" in dev|main) ;; *) echo "Unknown target" >&2; exit 1 ;; esac
# A rerun may see a newer target. Classify only the original event merge.
if ! git merge-base --is-ancestor "$BASE_SHA" "refs/remotes/origin/$BASE_REF" ||
   [ "$(git show -s --format=%P HEAD)" != "$BASE_SHA $HEAD_SHA" ]; then
  echo "Stale base or unexpected merge parents. Trigger a new PR event after refreshing the branch." >&2
  exit 1
fi
git diff --no-renames --name-only -z "$BASE_SHA...HEAD" -- > "$RUNNER_TEMP/paths"
git show "$BASE_SHA:tests/sim/risk-files.txt" > "$RUNNER_TEMP/base-risk"
printf '%s\n' "$PR_BODY" > "$RUNNER_TEMP/body"
Rscript --vanilla tests/sim/risk-tier.R "$RUNNER_TEMP/paths" "$RUNNER_TEMP/body" "$RUNNER_TEMP/base-risk"
