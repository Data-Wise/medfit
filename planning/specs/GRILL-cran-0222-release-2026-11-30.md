# GRILL: 0.22.2 CRAN fix release (2026-11-30)

Target: `planning/PLAN-0.22.2-cran-release-checklist-2026-11-30.md`. Interactive grill, one question at a time.

## Decision ledger

| # | Branch | Decision | Evidence |
|---|---|---|---|
| D1 | Version number | 0.22.2 from `dev`, not 0.21.4 (decided before the grill) | `R/`, `man/`, `NAMESPACE` identical between `v0.21.3` and `v0.22.1`; a 0.21.4 tag would sit off `main` and below GitHub's 0.22.1 |
| G1 | Submission timing | Prepare now; submit only when CRAN's email arrives (the 2026-12-08 fallback was dropped on 2026-12-06: the S7 rows cleared, so no 2026-12-11 deadline, and the gap would be about 10 days with no CRAN request) | CRAN flags a very short gap since the last update; citing CRAN's own notice is the cleanest justification; the S7 issue deadline is 2026-12-11 |
| G2 | Pre-submission evidence | Mocked C-order test plus win-builder; no extra macOS reproduction | The CRAN log shows `bad("a","B")` returned `"B:a"` on the failing flavors, so the skip condition is true there; the failure was 1 of 4,885 tests |
| G3 | Scope | Fix plus version metadata only. The maintainer first chose to fold in the old pending branches; the audit then showed nothing is missing, so scope stays at the fix | Seven stale branches checked against `dev` by file blob and added lines: all substantive content already landed; leftovers are NEWS draft text, one reworded sentence, and two planning-table lines |

## Pre-answered by the repo (no question asked)

- Package code is not at fault; only the test's locale assumption was wrong.
- The skip in #595 uses the same `sort(method = "shell")` call and locale as the mutant, so it covers the failure.

## Open questions

- Stale branches (`feature/docs-few-clusters-note`, `fix-covr-src-tests`, `fix-lifecycle-svg`, `docs-r4-fixes`, `few-clusters-t8`, `ci-docs-c8`, `ci-under-10min`): keep, delete, or silence the pacing nudge? Not decided.
- Does CRAN's check page clear the 0.3.2 ERROR rows and the S7 issue after 0.21.3 alone? Unconfirmed until CRAN rechecks the other flavors.
