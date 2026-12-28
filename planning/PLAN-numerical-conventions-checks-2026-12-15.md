# PLAN: detection checks for the numerical conventions ADR

Status: IN PROGRESS (updated 2026-12-18). C1, C3, C4, C6 and C7 are done (merged to `dev`); C2 and C5 are open (C2 is sized and
not scheduled; C5 is unsized). Drafted 2026-12-15 and revised the same day after several review rounds (the ADR's "Review
record"). Each remaining check needs the maintainer's go-ahead. It sizes the "to add" checks of
[`ADR-numerical-conventions-2026-12.md`](specs/ADR-numerical-conventions-2026-12.md) (N-1 to N-11, all `proposed`) so the
maintainer can pick. Each check is a separate task and a separate PR to `dev`.

## What already exists (checked 2026-12-15)

Several checks the first ADR draft listed as "to add" turned out to exist, and the ADR was corrected:

| Decision | Existing coverage |
|---|---|
| N-2, N-3 | `tests/sim/oracle213.R`, `oracle213-floor-check.R`, `sem-nonlinear-profile-gate.R`, restoration gate |
| N-1 | `test-sem-ml-log-scale.R` (#666, merged `3e068d9b`): the extreme-scale fixture |
| N-5 | `test-sem-branch-map.R` (partial; a `prod()` loop replacement survives): counts 65 to 2^31, `2^40`, `2^60`, the 2^53 text boundary, overflow to `Inf` |
| N-6 | `test-bootstrap-ncores-invariance.R` (#665, all five routes at `ncores` 1, 2, 4); `test-bootstrap-reproducibility.R` keeps `ncores` 1 against 2 |
| N-4 | `test-sem-mean-scale.R` (mean/SD 0 to 1e5, OLS oracle); mean-shift invariance in the MLM and MLMV QA files, at an additive 1000 only |
| N-8 | `gates` workflow and monthly record (no verified backend), one MKL and ATLAS spot check (smoke subset only, 2026-12-03) |
| N-10, N-11 | `test-locale-guard.R` (tests only, no scan of `R/`); `test-sem-mlfamily-guards.R` (does not pin the comparison at the cutoff) |

## Checks to add

Order is by value per cost. Size: S under half a day, M about a day, L more.

| # | ADR | Check | Size | Files | Planted defect it must fail |
|---|---|---|---|---|---|
| C1 | N-6 | **Done: #665 (`2935e777`), `tests/testthat/test-bootstrap-ncores-invariance.R`, 27 expectations pass (local-only tier).** One assertion per route (parametric, nonparametric, cluster, FIML parametric and nonparametric): the same seed gives identical `boot_estimates` for `ncores` 1, 2 and 4. The `ncores = 4` case is local-only, because `R CMD check --as-cran` refuses more than two cores | S | `test-bootstrap-reproducibility.R`, `test-bootstrap.R`, `test-bootstrap-fiml.R`, `local-only-tests.txt` | Draw the indices inside the worker |
| C2 | N-4 | The existing MLM and MLMV mean-shift tests use an additive 1000 (mean/SD about 1e3). Add a metamorphic test on **plain ML** fits that shifts every variable by k SD up to `1e6` and requires the same slopes, the SEs of the non-intercept parameters and the chi-square (measured 2026-12-15: 5e-12, 4e-11, 1e-10 at 1e6). Do not compare intercepts or their SEs, scaled statistics or the robust SEs of the MLM family: those move or drift (robust SEs 1e-5 to 2e-4 at 1e6, 0.18 at 1e7). Any bound on the MLM-family drift is provisional: no planted defect is available for N-7's bracket | S | `test-sem-mean-scale.R` | Disable the centered coordinates (`.sem_shift_ok()` to `FALSE`, `.sem_center_map()` to `NULL`): fits at k >= 1e5 stop with "no start converged" (verified; plain ML only, no planted defect is verified for the MLM family) |
| C3 | N-9 | **Done: `test-fixture-tolerances.R`, a marker-based scan (decided 2026-12-16: the whole-suite heuristic matched 19 files of mostly deterministic identities).** A static test that scans test files for frozen optimizer outputs and refuses a tolerance below `1e-6`, in both forms: `tolerance =` arguments and absolute bounds such as `expect_lt(max(abs(x - frozen)), 1e-6)` (the TL-6 test, `test-twolevel-native-fit.R:275-277`, has only the second form) | M | new `test-fixture-tolerances.R`, an allowlist | Pin a frozen optimizer output at `1e-10` |
| C4 | N-7 | **Done: `tests/testthat/test-gate-coverage.R` (test-only; the existing `source` column, no `gates.csv` change).** For each of the 16 `gates.csv` rows with a `tol_est` or `tol_se`: R1 `source` names a non-driver token of the row's own `mutants`; R2 it states the word `baseline` or `measured` followed within 150 characters by a decimal or e-notation number (dates, issue references, versions, git SHAs and bare integers such as row counts excluded; deliberately loose); R3 a literal `margin <number>` token (`margin` starts a word, the number is plain and not followed by an alphanumeric, `_` or `-`). Known gaps are allowlisted with a ratchet: 7 core gaps, each excusing only its own rule (`parity`, `constrained`, `se`, `stationarity`, `restoration` fail R1; `nonlinear-profile`, `nonlinear-parity` fail R2; the driver-only rows need real defects in a tier-2 `gates.csv` PR) and the margin token deferred for all 16 existing rows; the ratchet also reports an invalid core rule and a duplicate core or margin entry. The review-checklist line "which planted defect fails this tolerance, what is the clean error, and by what margin?" is in N-7 and `CONTRIBUTING.md` | S | `test-gate-coverage.R`, the checklist text | A gate row with a tolerance and a `source` that names no defect (an empty `source` is not a defect today) |
| C5 | N-8 | Not sized: depends on the open gate-verification protocol in the ADR (which gates run on both backends, on which revision, with what receipt). Candidate follow-ups, not requirements: per-shard backend verification and a fail on unknown or mismatch in `run.sh`, `gates.yaml` and `qc_merge()`; the four candidate controls listed in N-8. `noLD` and MKL are named gaps with no prescribed run; any run is optional future coverage work | open | `tests/sim/linux/run.sh`, `.github/workflows/gates.yaml`, `tests/sim/qc-lib.R`, the release checklist | See the candidate controls in the ADR |
| C7 | N-11 | **Done: exact-cutoff expectations in `test-sem-mlfamily-guards.R`; the `<=` to `<` mutant fails 3 of them.** One expectation exactly at the cutoff: `.sem_mlfamily_degenerate(1e-9, NULL, 10, 1)` must be `"trace_ratio"` (the `<=` to `<` mutant at `R/sem-mlr.R:450` passes the suite today) | S | `test-sem-mlfamily-guards.R` | `<=` changed to `<` |
| C6 | N-1 | **Done: #666 (`3e068d9b`), `tests/testthat/test-sem-ml-log-scale.R`.** Extreme-scale fixture whose raw product under- or overflows. The grep line for `det(` is in the ADR's N-1 detection | S | one test file | The raw product in place of the log sum |

## Findings that change the ADR or the plan

1. **N-9 is mis-scoped.** The ADR says to refuse any frozen-fixture tolerance below `1e-6`. `test-sem-frozen-v080.R` pins
   deterministic arithmetic at fixed parameters (the objective and gradient at `1e-12`, the observed information at `1e-9`).
   Those are not optimizer outputs and would fail the rule as written. TL-6 is about optimizer outputs. The ADR now scopes N-9
   to optimizer outputs; C3 still needs a rule for telling the two apart before it can be written.
2. **C4 can avoid the risk tier.** `tests/sim/gates.csv` is listed in `tests/sim/risk-files.txt`, so a new column there is a
   high-risk change with the seven-item checklist. Using the existing `source` column keeps C4 out of that path.
3. **C6 should not touch the agent files.** `scripts/harness_parity.py` hashes the orchestrator exception blocks against
   `scripts/harness-pins.json` and validates agent headers separately, so checklist lines added to `.claude/agents/` or
   `.claude/skills/` risk a parity failure, and the `.agents/` copy would have to follow. Keep the lines in the ADR or the
   release checklist unless the maintainer wants a harness change.
4. **C1 found no defect.** All five routes are invariant to `ncores` (#665; 27 expectations pass, and the planted
   draw-in-worker defect fails it).
5. **The bootstrap routes seed the caller's stream and do not restore it** (`R/bootstrap.R`, `R/bootstrap-fiml.R`); probmed does the
   same on purpose. The ADR no longer treats that as a violation; documenting it is the maintainer's call. Not a check.
6. **Which BLAS the GitHub runner uses is consistent with OpenBLAS, not verified.** `qc-history.csv` records a path string and
   the gates log selects the alternative "in auto mode"; neither shows the mapped library. The reference BLAS has no CI run, only
   the local Docker image. The release protocol is an open decision in the ADR (N-8).

## Candidate defects and docs fixes found by the review (verified 2026-12-15; R item 1 fixed by PR #695 (issue #685))

R behavior (a maintainer call whether to file):

1. **Floor warning names a user bound.** Fixed by PR #695 (issue #685). `.sem_optimize()` intersected the floored ids with
   `fit$active` (`at_lb | at_ub`), so a user upper bound or a stricter user lower bound on a variance in a nonlinear
   row was reported as "at the solver floor". Reproduced on a nonlinear-constraint fit with `Vm < 0.5 * vm` and
   `Vm > 1.5 * vm`. Since #695 the floor message is kept for the real floor and a user bound gets its own warning;
   estimates are unchanged.
2. **MLM-family accuracy with location, on one chain model.** The `"MLM"` statistic and robust SEs lose accuracy with location
   (robust SEs 1e-5 to 2e-4 at mean/SD 1e6, 0.18 at 1e7; `tr(U Gamma)` 2e-4 at 1e6), first in the raw-unit V and meat; the `"MLMV"`
   expression's error disappears when built in centered coordinates. Other models were not tested. NEWS documents the scaled
   statistics, not the SEs.
3. **Three `mclapply()` calls in `R/bootstrap.R` omit `mc.set.seed = FALSE`** (the FIML route has it). No failure found; relevant
   only to a user `statistic_fn` that draws.

Docs and tooling:

- NEWS 0.23.0 attributes the scaled-statistic loss to fourth moments from raw data; `.sem_mlm_gamma()` centers, and the loss is
   in the raw-unit V and meat on the one model tested (item 2 above), not in `D'WD`, which is inverted in centered coordinates.
- `gates.yaml` line 5, `NEWS.md` lines 1285 and 1374, the first lines of `tests/sim/linux/Dockerfile` and issue #238 call the
   runner's BLAS "reference"; the evidence is consistent with OpenBLAS. `rst_blas()` (`tests/sim/restoration-common.R:119-120`) labels MKL and ATLAS "ref".
- TL-7's figures (0.1898 against 0.1792, 5.6%, `Cov(a_w, a_b)` -0.00195) do not match the `unb40` fixture in the current tree
   (0.1641 against 0.1567, 4.5%, -0.00117).

## Not verified

- The N-5 variant that allocates the grid before the cap check; the `prod()` long-double difference on an x86 machine; the `noLD` and MKL claims; the N-10 sorts under another locale
  (read, not run); the order of `runner.R` in medsim; Codex's already-confirmed items.

## Open questions

- Optional coverage work, not a requirement: does the `rhub` platform list offer a `noLD` build? If not, a local R built with
  `--disable-long-double`, or a note that only CRAN's own farm can run it.
- Where does the release checklist live, and does it take a new item without a harness change?
- Should N-1 (no medfit finding behind it) wait for an incident, or get the fixture anyway?

## Out of scope

No change to `R/`, the solver, the objective or any gate. Moving the ADR decisions from `proposed` to `decided` is the
maintainer's call after review.

## Verification when a check is written

Run the new test against the planted defect first and see it fail, then against the clean tree and see it pass. Quote both
outcomes in the PR body. C3 and C4 touch `tests/testthat/` only, so the docs-only and test tiers of `pre-pr-testing` apply.
