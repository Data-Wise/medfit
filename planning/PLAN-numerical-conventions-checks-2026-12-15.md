# PLAN: detection checks for the numerical conventions ADR

Status: DRAFT, 2026-12-15. Nothing here is scheduled or authorized. It sizes the "to add" checks of
[`ADR-numerical-conventions-2026-12.md`](specs/ADR-numerical-conventions-2026-12.md) (N-1 to N-11, all `proposed`) so the
maintainer can pick. Each check is a separate task and a separate PR to `dev`.

## What already exists (checked 2026-12-15)

Several checks the first ADR draft listed as "to add" turned out to exist, and the ADR was corrected:

| Decision | Existing coverage |
|---|---|
| N-2, N-3 | `tests/sim/oracle213.R`, `oracle213-floor-check.R`, `sem-nonlinear-profile-gate.R`, restoration gate |
| N-5 | `test-sem-branch-map.R`: counts 65 to 2^31, `2^40`, `2^60`, the 2^53 text boundary, overflow to `Inf` |
| N-6 | `test-bootstrap-reproducibility.R`: `ncores` 1 against 2, nonparametric and cluster paths |
| N-4 | `test-sem-mean-scale.R` (mean/SD 0 to 1e5, OLS oracle); mean-shift invariance in the MLM and MLMV QA files |
| N-8 | `gates` workflow, monthly OpenBLAS record, one MKL and ATLAS spot check (smoke subset only, 2026-12-03) |
| N-10, N-11 | `test-locale-guard.R`; `test-sem-mlfamily-guards.R` |

## Checks to add

Order is by value per cost. Size: S under half a day, M about a day, L more.

| # | ADR | Check | Size | Files | Planted defect it must fail |
|---|---|---|---|---|---|
| C1 | N-6 | One assertion per route (parametric, nonparametric, cluster, FIML parametric and nonparametric): the same seed gives identical `boot_estimates` for `ncores` 1, 2 and 4. The `ncores = 4` case is local-only, because `R CMD check --as-cran` refuses more than two cores | S | `test-bootstrap-reproducibility.R`, `test-bootstrap.R`, `test-bootstrap-fiml.R`, `local-only-tests.txt` | Draw the indices inside the worker |
| C2 | N-4 | Audit the shift sizes in the existing mean-shift tests; add a metamorphic test that shifts every variable by `1e6 * sd` and requires the same slopes and their SEs (intercepts move with the shift, and the scaled statistics lose accuracy at mean/SD 1e5 to 1e7, NEWS 0.23.0, with MLMV and MLMVS returning `NA` from about 1e4, so neither is compared) | S | `test-sem-mean-scale.R` | Form the moments from uncentered data |
| C3 | N-9 | A static test that scans test files for `tolerance =` values on frozen optimizer outputs and refuses one below `1e-6` | M | new `test-fixture-tolerances.R`, an allowlist | Pin a frozen optimizer output at `1e-10` |
| C4 | N-7 | Require the existing `source` column of `tests/sim/gates.csv` to name where each `tol_est` and `tol_se` came from; add a review-checklist line "which planted defect fails this tolerance?" | S | `test-gate-coverage.R`, the checklist text | A gate row with a tolerance and an empty `source` |
| C5 | N-8 | Release-checklist items: a `noLD` run, and the full suite and gates on MKL | M, manual | `planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md`, the release checklist | A threshold that passes only on reference BLAS |
| C6 | N-1 | Extreme-scale fixture whose raw product under- or overflows, plus a grep line in the review checklist for `det(` | S | one test file | The raw product in place of the log sum |

## Findings that change the ADR or the plan

1. **N-9 is mis-scoped.** The ADR says to refuse any frozen-fixture tolerance below `1e-6`. `test-sem-frozen-v080.R` pins
   deterministic arithmetic at fixed parameters (the objective and gradient at `1e-12`, the observed information at `1e-9`).
   Those are not optimizer outputs and would fail the rule as written. TL-6 is about optimizer outputs. C3 needs the ADR
   amended to say so, and a rule for telling the two apart, before it can be written.
2. **C4 can avoid the risk tier.** `tests/sim/gates.csv` is listed in `tests/sim/risk-files.txt`, so a new column there is a
   high-risk change with the seven-item checklist. Using the existing `source` column keeps C4 out of that path.
3. **C6 should not touch the agent files.** `scripts/harness_parity.py` hashes the orchestrator exception blocks against
   `scripts/harness-pins.json` and validates agent headers separately, so checklist lines added to `.claude/agents/` or
   `.claude/skills/` risk a parity failure, and the `.agents/` copy would have to follow. Keep the lines in the ADR or the
   release checklist unless the maintainer wants a harness change.
4. **C1 may find a defect, not just a gap.** If a route draws inside the workers, `ncores` changes its results and the fix is
   an R change, which this plan does not cover. That would be a separate bug report.
5. **The bootstrap routes seed the caller's stream and do not restore it** (`R/bootstrap.R`, `R/bootstrap-fiml.R`), which is
   against N-6's restore rule as first written. The ADR now records this as a gap for a maintainer ruling. It is not a check.
6. **Which BLAS the GitHub runner uses is documented inconsistently** (`Dockerfile` against `gates.yaml` and NEWS). C5 should
   first record `extSoftVersion()` in the gate output so the fact is measured, not asserted.

## Open questions

- Does the `rhub` platform list offer a `noLD` build? If not, C5 needs a local R built with `--disable-long-double`, or a note
  that only CRAN's own farm can run it.
- Where does the release checklist live, and does it take a new item without a harness change?
- Should N-1 (no medfit finding behind it) wait for an incident, or get the fixture anyway?

## Out of scope

No change to `R/`, the solver, the objective or any gate. Moving the ADR decisions from `proposed` to `decided` is the
maintainer's call after review.

## Verification when a check is written

Run the new test against the planted defect first and see it fail, then against the clean tree and see it pass. Quote both
outcomes in the PR body. C3 and C4 touch `tests/testthat/` only, so the docs-only and test tiers of `pre-pr-testing` apply.
