# SPEC: run each test and check once

**Date:** 2026-12-24 | **Status:** approved by the maintainer and implemented 2026-12-24.
**Base:** `origin/dev` at `0596d803` (0.25.0.9000).
**Reviews:** two independent read-only reviews of the first five proposals (Codex and a Claude agent), 2026-12-24.
**Not authorized by this spec:** a release, a merge to `main`, branch-protection changes, any change to a gate's content.

## 1. Objective

Stop running the same test or check twice on the same code, without losing a defect that only the dropped run would
catch.

Success: each change in section 3 names the run it removes and the evidence that something else still covers it. No
required check on `main`, simulation gate or test is removed.

## 2. What the reviews changed

| # | First proposal | Codex | Claude agent | Decision |
|---|---|---|---|---|
| P1 | One full run per release | change | change | **Adopt, changed** (D1) |
| P2 | Skip repeated checks after a merge to `main` | change | drop | **Drop** (D2) |
| P3 | No quick run before the full suite | change | change | **Adopt, changed** (D3) |
| P4 | Full suite once, after review | keep | change wording | **Adopt as wording** (D4) |
| P5 | Fewer local site builds | drop | change | **Adopt, narrower** (D5) |

## 3. Decisions

### D1. One full run per release, on the final commit

**Now:** the release-candidate PR runs tier 2 because it changes `DESCRIPTION`, then `scripts/check-release-local.sh`
runs every test file again. The back-merge PR that bumps `dev` also changes `DESCRIPTION`, so it falls under tier 2 too.

**Change:**

- A `DESCRIPTION` diff that touches only the `Version:` and `Date:` lines no longer triggers tier 2. Any other `DESCRIPTION` change
  still does, and so does every other tier 2 trigger in the same PR.
- The full run "before a release candidate" is dropped. `check-release-local.sh` runs once, on the last `dev` commit
  before the PR to `main`, and is the only full run of the release. The run after about five merged tier 1 PRs stays.
- The receipt records the ordinary suite's totals and exit status and the git tree ID. Today it lists only the
  local-only files and gates, so `check-local-full.sh` alone writes the same GREEN.
- If the check is red, the fix goes through a PR and the check runs again on the new final commit.

**Why the final commit and not the candidate:** commits followed the candidate in three of the last four releases
(0.24.0, 0.24.2, 0.25.0), so a receipt taken on the candidate would usually have been stale.

**Saves:** one tier 2 run (25 to 33 minutes) per release, and a second one where the back-merge PR runs it.
**Cost:** a failure that only the full suite catches shows up after the candidate PR merges, not before.

### D2. Checks after a merge to `main` stay

The runs overlap, but dropping them is not safe or useful:

- Two pushes to `main` failed although the merged code was identical to the PR's: `84cf62fc` (2026-06-12, package check,
  which had passed on the PR) and `ba17d8d9` (2026-10-26, coverage, which had not run on the PR).
- No waiting time is saved: the site deploy runs anyway and finishes last.
- Codecov uploads are only required to succeed on that push, and `test-ci-workflows.R` requires the coverage run.

### D3. Tier 2 no longer includes tier 1's test runs

**Now:** tier 2 is "tier 1, then the full suite", so the hosted-mode run (246 s) and the touched-area files run twice.

**Change:** tier 2 is `check-dev.py` plus `check-local.sh --full-tests`. The hosted-mode run stays in tier 1. It is also
added to tier 2 when the PR changes `tests/testthat.R`, `helper-local-only.R`, `local-only-tests.txt` or a workflow.

**Gap to close first:** testthat fails on a new, uncommitted snapshot only when `CI=true`. Locally it writes the file and
passes. `check-local.sh --full-tests` must therefore fail when `tests/testthat/_snaps` has uncommitted changes after the
run. The two-worker mode already does this.

The only other CI-only difference found is one pinned value in `test-bootstrap-task-seeds.R`, and there the full suite is
stricter.

**Saves:** about 4 minutes per tier 2 PR, plus the touched-area run.

### D4. Reviews run affected tests, the tier runs once

"One gates run per revision" already says this for our own PRs. Extend it to every PR, contributors' included:

> During review, run the affected test files and the structural guards (`test-gate-coverage`, `test-adr-front-matter`,
> the docs-consistency tests). Run the selected tier once, on the final revision merged with `origin/dev`, with no review
> finding open.

It says "selected tier", not "full suite", so tier 1 PRs do not grow. Example: PR #763 had a full run (32,729 checks)
before two fixes were requested, so it needs another one.

### D5. Site index check always, site build only when needed

**Now:** any rendered change calls for `check-dev.py --site`, and the push to `dev` builds the same site again (9 min
hosted for #776).

**Change:**

- `check-dev.py` always runs `pkgdown::check_pkgdown()` (34 s measured). An export missing from `_pkgdown.yml` stops the
  site build, and no other check on a `dev` PR was found that catches it.
- `--site` is not needed when the rendered change is only `NEWS.md` or help text (`man/` and roxygen comments).
- `--site` stays required for code in `R/` that articles run, `vignettes/`, `README.md`, `_pkgdown.yml`, `pkgdown/` and
  the site scripts.
- After the merge, confirm that the dev deploy succeeded. A failed deploy leaves the old site up.

**Saves:** one local site build on PRs that change only help text or NEWS.

## 4. Tasks

One PR to `dev`, three commits.

| Task | Files | Done when |
|---|---|---|
| T1. Runners (D1, D3) | `scripts/check-local.sh`, `check-release-local.sh`, `check-local-full.R`, and their tests | An uncommitted snapshot fails `--full-tests`. A receipt without passing suite totals is not GREEN. Both are shown by a planted defect. |
| T2. Package check (D5) | `scripts/check-dev.py`, `check_selection.py`, and their tests | A planted export missing from `_pkgdown.yml` fails without `--site`. |
| T3. Rules (D1, D3 to D5) | `CLAUDE.md`, `scripts/README.md`, `scripts/check-agent-reports.R` and its test, `.claude/agents/medfit-gates.md`, both copies of the orchestrator and risk-tier skills, `harness-pins.json` | A Version-only diff is accepted as tier 1 and a dependency change is refused. `harness_parity.py` passes. No file still says "tier 1, then the full suite". |

**Verification of that PR:** the script tests above, then tier 1 once, including the hosted-mode run. No simulation gate
and no full suite, unless the final diff matches a tier 2 trigger. The new release check is first used for 0.26.0.

## 5. Boundaries

- **Always:** when it is unclear whether a run is a repeat, run it.
- **Ask first:** dropping any other run, changing a workflow, reusing a result across different code.
- **Never:** remove a required check, a gate or a test file; count a partial run as a release receipt.

## 6. Left out

- Reusing a receipt between commits with the same tree. D1 makes it unnecessary.
- Running the tests with suggested packages hidden before the release PR. It would have saved 0.25.0 a second hosted
  round, but it adds a run, so it is a separate decision.

## 7. Not verified

- Whether the back-merge PR #772 ran tier 2.
- Why the package check failed on `main` on 2026-06-12 (its log has expired).
- The time a local site build takes.

## 8. Accepted trade-off

D1 accepts finding a full-suite failure after the candidate PR merges. The alternative keeps tier 2 on the candidate and
gives up most of the saving. The maintainer accepted it on 2026-12-24: `dev` is not a release, and the check still blocks the PR to
`main`.
