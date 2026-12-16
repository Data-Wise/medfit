# PLAN: detection checks for the numerical conventions ADR

Status: DRAFT, 2026-12-15, revised the same day after a verified Codex review (the ADR's "Review record"). Nothing here is scheduled or authorized. It sizes the "to add" checks of
[`ADR-numerical-conventions-2026-12.md`](specs/ADR-numerical-conventions-2026-12.md) (N-1 to N-11, all `proposed`) so the
maintainer can pick. Each check is a separate task and a separate PR to `dev`.

## What already exists (checked 2026-12-15)

Several checks the first ADR draft listed as "to add" turned out to exist, and the ADR was corrected:

| Decision | Existing coverage |
|---|---|
| N-2, N-3 | `tests/sim/oracle213.R`, `oracle213-floor-check.R`, `sem-nonlinear-profile-gate.R`, restoration gate |
| N-5 | `test-sem-branch-map.R`: counts 65 to 2^31, `2^40`, `2^60`, the 2^53 text boundary, overflow to `Inf` |
| N-6 | `test-bootstrap-ncores-invariance.R` (#665, all five routes at `ncores` 1, 2, 4); `test-bootstrap-reproducibility.R` keeps `ncores` 1 against 2 |
| N-4 | `test-sem-mean-scale.R` (mean/SD 0 to 1e5, OLS oracle); mean-shift invariance in the MLM and MLMV QA files, at an additive 1000 only |
| N-8 | `gates` workflow, monthly OpenBLAS record, one MKL and ATLAS spot check (smoke subset only, 2026-12-03) |
| N-10, N-11 | `test-locale-guard.R` (tests only, no scan of `R/`); `test-sem-mlfamily-guards.R` (does not pin the comparison at the cutoff) |

## Checks to add

Order is by value per cost. Size: S under half a day, M about a day, L more.

| # | ADR | Check | Size | Files | Planted defect it must fail |
|---|---|---|---|---|---|
| C1 | N-6 | **Done: #665 (`2935e777`), 22 expectations pass.** One assertion per route (parametric, nonparametric, cluster, FIML parametric and nonparametric): the same seed gives identical `boot_estimates` for `ncores` 1, 2 and 4. The `ncores = 4` case is local-only, because `R CMD check --as-cran` refuses more than two cores | S | `test-bootstrap-reproducibility.R`, `test-bootstrap.R`, `test-bootstrap-fiml.R`, `local-only-tests.txt` | Draw the indices inside the worker |
| C2 | N-4 | The existing MLM and MLMV mean-shift tests use an additive 1000 (mean/SD about 1e3). Add a metamorphic test on **plain ML** fits that shifts every variable by k SD up to `1e6` and requires the same slopes, the SEs of the non-intercept parameters and the chi-square (measured 2026-12-15: 5e-12, 4e-11, 1e-10 at 1e6). Do not compare intercepts or their SEs, scaled statistics or the robust SEs of the MLM family: those move or drift (robust SEs 1e-5 to 2e-4 at 1e6, 0.18 at 1e7). Any bound on the MLM-family drift is provisional: no planted defect is available for N-7's bracket | S | `test-sem-mean-scale.R` | Disable the centered coordinates (`.sem_shift_ok()` to `FALSE`, `.sem_center_map()` to `NULL`): fits at k >= 1e5 stop with "no start converged" (verified; plain ML only, no planted defect is verified for the MLM family) |
| C3 | N-9 | A static test that scans test files for frozen optimizer outputs and refuses a tolerance below `1e-6`, in both forms: `tolerance =` arguments and absolute bounds such as `expect_lt(max(abs(x - frozen)), 1e-6)` (the TL-6 test, `test-twolevel-native-fit.R:275-277`, has only the second form) | M | new `test-fixture-tolerances.R`, an allowlist | Pin a frozen optimizer output at `1e-10` |
| C4 | N-7 | The `source` column of `tests/sim/gates.csv` is non-empty on 34 of 34 rows, so requiring it non-empty checks nothing. Decide what the text must contain (the planted defect and the margin, for the 16 rows with a `tol_est` or `tol_se`) before writing the check; add a review-checklist line "which planted defect fails this tolerance, and by what margin?" | S | `test-gate-coverage.R`, the checklist text | A gate row with a tolerance and a `source` that names no defect (an empty `source` is not a defect today) |
| C5 | N-8 | Positive BLAS identification (candidate follow-up, no edit to `tests/sim/` or workflows here): per shard, record `extSoftVersion()["BLAS"]`, `La_library()`, their resolved real paths and (Linux) the mapped library files; classify the mapped file against an allowlist (a name such as `libRblas` is not identification), with `unknown` reported as unknown and never as `ref`; select the backend explicitly and verify the active library afterward; assert the expected backend in `run.sh` and `gates.yaml` and fail on unknown or mismatch; make `qc_merge()` fail or list every value when shards disagree. Not measurable from the tree: OpenBLAS CPU kernel and thread count. Release-checklist items: a reference-BLAS gate run from the Docker image (no CI workflow runs it), a `noLD` run, and the full suite and gates on MKL | M, manual | `planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md`, the release checklist | A threshold that passes only on OpenBLAS (#238 shape) must fail the Docker run; one that passes only on reference BLAS (#276 shape) must fail the runner |
| C7 | N-11 | One expectation exactly at the cutoff: `.sem_mlfamily_degenerate(1e-9, NULL, 10, 1)` must be `"trace_ratio"` (the `<=` to `<` mutant at `R/sem-mlr.R:450` passes the suite today) | S | `test-sem-mlfamily-guards.R` | `<=` changed to `<` |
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
4. **C1 found no defect.** All five routes are invariant to `ncores` (#665; 22 expectations pass, and the planted
   draw-in-worker defect fails it).
5. **The bootstrap routes seed the caller's stream and do not restore it** (`R/bootstrap.R`, `R/bootstrap-fiml.R`); probmed does the
   same on purpose. The ADR no longer treats that as a violation; documenting it is the maintainer's call. Not a check.
6. **Which BLAS the GitHub runner uses is settled: OpenBLAS** (`qc-history.csv` records `extSoftVersion()`; gates run 49645683259
   installs `libopenblas0-pthread`). The reference BLAS has no CI run, only the local Docker image, which C5 now says.

## Candidate defects and docs fixes found by the review (verified 2026-12-15; none fixed or filed)

R behavior (a maintainer call whether to file):

1. **Floor warning names a user bound.** `R/sem-optim.R:584-585` intersects the floored ids with `fit$active`
   (`at_lb | at_ub`), so a user upper bound or a stricter user lower bound on a variance in a nonlinear row is reported as
   "at the solver floor". Reproduced on a nonlinear-constraint fit with `Vm < 0.5 * vm` and `Vm > 1.5 * vm`.
2. **MLM family combines raw-unit V and meat.** Scaled statistics and robust SEs lose accuracy with location (robust SEs
   1e-5 to 2e-4 at mean/SD 1e6, 0.18 at 1e7; `tr(U Gamma)` 2e-4 at 1e6). The stage table in the ADR's N-4 shows the loss first
   appears in the raw-unit V and meat (`eps * k^2`), not in Gamma, W or D. NEWS documents the scaled statistics, not the SEs.
3. **Three `mclapply()` calls in `R/bootstrap.R` omit `mc.set.seed = FALSE`** (the FIML route has it). No failure found; relevant
   only to a user `statistic_fn` that draws.

Docs and tooling:

- NEWS 0.23.0 attributes the scaled-statistic loss to fourth moments from raw data; `.sem_mlm_gamma()` centers, and the loss is
   in the raw-unit V and meat (item 2 above), not in `D'WD`, which is inverted in centered coordinates.
- `gates.yaml` line 5, `NEWS.md` lines 1285 and 1374, the first lines of `tests/sim/linux/Dockerfile` and issue #238 call the
   runner's BLAS "reference"; it is OpenBLAS. `rst_blas()` (`tests/sim/restoration-common.R:119-120`) labels MKL and ATLAS "ref".
- TL-7's figures (0.1898 against 0.1792, 5.6%, `Cov(a_w, a_b)` -0.00195) do not match the `unb40` fixture in the current tree
   (0.1641 against 0.1567, 4.5%, -0.00117).

## Not verified

- The N-5 variant that allocates the grid before the cap check; the `noLD` and MKL claims; the N-10 sorts under another locale
  (read, not run); the order of `runner.R` in medsim; Codex's already-confirmed items.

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
