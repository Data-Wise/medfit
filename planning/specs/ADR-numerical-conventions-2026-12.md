---
decisions:
  - {id: N-1, title: "Products, ratios and determinants of quantities that can over- or underflow are computed and compared on the log scale", status: proposed, date: 2026-12-15}
  - {id: N-2, title: "Variance and boundary parameters get a floor in the variable's natural unit, never in absolute units, and an active floor is reported", status: proposed, date: 2026-12-15}
  - {id: N-3, title: "A threshold on a scale-dependent quantity is relative to that quantity's own scale; a solver status code is not a certificate", status: proposed, date: 2026-12-15}
  - {id: N-4, title: "No result may depend on extended-precision accumulation; moments are formed from centered data", status: proposed, date: 2026-12-15}
  - {id: N-5, title: "Counts are checked for overflow before each multiply, typed by size, and labeled approximate above 2^53", status: proposed, date: 2026-12-15}
  - {id: N-6, title: "Random indices are drawn in the parent process before any parallel work, so a seed gives the same result for any ncores; the caller's RNG state is restored", status: proposed, date: 2026-12-15}
  - {id: N-7, title: "Every tolerance is derived from the measured error of the reference, fixed before the comparison, and validated by a planted defect", status: proposed, date: 2026-12-15}
  - {id: N-8, title: "A numerical gate is valid for the BLAS it ran on; reference BLAS and OpenBLAS are both required before a release; noLD, and the full suite and gates on MKL, are named gaps", status: proposed, date: 2026-12-15}
  - {id: N-9, title: "Frozen optimizer fixtures are pinned at 1e-6 and record their platform; bit identity is checked locally only", status: proposed, date: 2026-12-15}
  - {id: N-10, title: "No result depends on locale collation; a test that changes the locale must prove the change took effect", status: proposed, date: 2026-12-15}
  - {id: N-11, title: "A statistic computed through cancellation is refused or returned as NA below a documented cutoff, never returned as roundoff", status: proposed, date: 2026-12-15}
---

# ADR: numerical conventions

Status: PROPOSED, 2026-12-15 (draft for maintainer review; no R code, test or CI change; the one `CLAUDE.md` pointer line was
added after approval). Requested by the rforge session after a read-only review of medfit's numerics practice.

## Context

medfit already has strong numerical machinery at the CI stage: independent oracles, planted defects, the OpenBLAS runner,
the seven-item risk-tier checklist (`CLAUDE.md`, "Optimizer quality control") and the two-level tolerance rules TL-1 to TL-7
(`ADR-twolevel-oracle-tolerances-2026-11-18.md`). What it lacks is one cross-cutting rulebook at the method and spec stage.
The numerical findings below were each a design-time choice that surfaced late, in a gate, on a particular runner, or on CRAN:

| Finding | Where it surfaced | Decision |
|---|---|---|
| #213: constrained fits stepped to a negative variance | simulation gate | N-2 |
| #238, #276: floor fixture (R-squared of 1 - 1e-6) kept a wrong-branch optimum on the reference-BLAS Linux runner | `gates` workflow | N-3, N-8 |
| 64-branch cap: product counts above 2^53 are approximate, `Inf` on overflow | review | N-5 |
| #247, #251: bootstrap resamples depended on `ncores` | review | N-6 |
| #594, #595: locale-collation test failed on three CRAN macOS flavors | CRAN | N-10 |
| Scaled statistics lose accuracy at mean/SD above about 1e5; MLMV and MLMVS return `NA` from a trace ratio near 1e-8 | measured, documented in NEWS | N-4, N-11 |

This ADR does not restate TL-1 to TL-7. N-7 and N-9 generalize them to every oracle and fixture in medfit, and TL-1 to TL-7
stay in force for the two-level oracles. A change to a rule here is a new decision in this file with `supersedes:`, not an
edit to a test.

## How to read each decision

Each decision gives: the **rule**; the **evidence** (a medfit finding id, or "none: convention" where no incident backs it);
a **detection recipe**; the **planted defect** that must fail it; the **owner** (the first stage that must apply it: method,
spec, implementation, review or CI); and the **scope**: *MediationVerse* (probmed, RMediation, medsim also adopt it) or
*medfit only*. "Exists" names a check already in the tree; "to add" names one this ADR calls for but does not write.

## Decisions

**N-1. Log scale.** Scope: MediationVerse. Owner: method.

- Rule: a product, ratio or likelihood factor over many terms, or over terms that span many orders of magnitude, is formed as
  a sum of logs, and a comparison between two such quantities is made on the log scale with a margin that scales with
  `max(1, |log value|)`. A log determinant comes from a Cholesky factor (`2 * sum(log(diag(ch)))`), never from `det()`.
  Write `log1p` and `expm1` where an argument is near zero.
- Evidence: none: convention. Code already follows it: `.sem_logdet()` in `R/sem-ml.R`, the log-scale feasibility test with
  margin `16 * .Machine$double.eps * max(1, abs(log_ratio))` in `R/sem-nonzero.R`, `log1p` in `R/sem-fiml.R`. No failure
  motivated it, so the rule rests on the standard numerics literature (for example the `log1mexp` note in Rmpfr and
  SciPy's `logsumexp`), not on a medfit finding.
- Detection: review checklist line: in a diff that touches `R/`, grep for `det(` and for `prod(`, and read every hit over
  probabilities, counts or likelihood terms. Exists: the extreme-scale fixture `tests/testthat/test-sem-ml-log-scale.R`
  (a regression guard, not a fix: no medfit incident motivated N-1).
- Planted defect: replace the log-sum in the branch feasibility test with the raw product, or `.sem_logdet()` with
  `log(det(m))`; the extreme-scale fixture must fail (verified 2026-12-15 on three variants, see the PR). A two-factor
  product that underflows to 0 or overflows to `Inf` does not by itself change a decision, because rounding to nearest is
  monotone, so "factors near 1e-200" alone cannot fail a raw product. The cases found so far that do: a product that
  rounds onto the subnormal ratio `2^-1074`, a product that rounds up to `Inf` within roundoff of `.Machine$double.xmax`,
  and boxes within a few `eps` of the ratio (the margin tests). This is a list of cases found, not a complete one.
- Verified 2026-12-15: the fixture also fails under nine changes to the margin in `.sem_sign_bounds()` (0, x100, x0.01,
  x0.5, x2, a fixed 1e-3, no `|log_ratio|` scaling, no `max(1, .)`, `max(10, .)`), under hardcoded indices, no sign
  clipping, swapped returned bounds, corrupted returned signs, `lb >= ub`, and a pivoted `chol()` in `.sem_logdet()`; the
  version before this revision passed under hardcoded indices, no sign clipping, swapped returned bounds and corrupted
  returned signs. The margin is pinned to within
  a factor of about 1.5 to 2 on each side, not exactly. Not killed: `<=` for `<` in the two margin comparisons and `<`
  for `<=` in the zero-bound tests (an exact tie on a continuum, or the same answer through `log(0)`), which are
  equivalent in practice. Each decision was also checked against a one-ulp change of any single log.
- Known issue (Data-Wise/medfit#667, not fixed here): the margin `16 * eps * max(1, |log_ratio|)` does not scale with the
  size of the individual logs. For the point box `c(2^k, r * 2^-k)`, whose product is exactly the ratio `r`,
  `.sem_sign_bounds()` proves the feasible branch empty at some `k`: ratio 7 from `k = 95` (and at every `k` from 184 to
  300), ratio 1.5 from `k = 48` (factors about 5.3e28 apart), ratio 3 from `k = 51`, ratio 1 never up to 300, because
  `sum(log(lo))` cancels two logs of size `0.69 * k`. The onset is not monotone in `k`, so no minimum separation is claimed.
  Real exposure depends on what bounds real fits pass to the function, which was not measured. A fix is a maintainer
  decision (the fixture asserts the working scales unconditionally and skips only the four failing ones while the code is wrong). One
  candidate fix, margin `16 * eps * max(1, |log_ratio|, |log(lo)|, |log(hi)|)` taken over the finite logs only, passes the
  whole fixture; the same formula without the finite filter is infinite whenever a bound is 0 or `Inf` and fails 7
  expectations. Checked against the fixture only, not against real fits.

**N-2. Variance and boundary floors.** Scope: the principle is MediationVerse; the numbers are medfit only. Owner: method,
then spec.

- Rule: a parameter that must stay positive gets a lower bound expressed in the variable's natural unit (its variance), so
  the bound does not move with the data scale. The current value is `1e-4` times the natural unit for variances in a
  nonlinear row. An active floor is reported by a warning and pinned in the covariance, never left as a free direction. A
  solution that is inadmissible without a floor (a negative level-2 variance) is an error, not a clamped value.
- Evidence: #213 (stepped to a negative variance, or a wrong sign branch with a likelihood-ratio statistic of 1459 where 0 is
  right); NEWS 0.11.0, and the active-floor covariance note under the nonlinear constraints entry.
- Detection: exists: `tests/sim/oracle213.R` and `oracle213-floor-check.R` with variances from 1e-3 to 1e3 and the profile
  likelihood oracle `tests/sim/sem-nonlinear-profile-gate.R`.
- Planted defect: a floor in absolute units (fixed `1e-4`); the extreme-scale floor fixture must fail it. The `mutants`
  column of `tests/sim/gates.csv` is where the switch lives.

**N-3. Relative thresholds; status is not a certificate.** Scope: medfit only (the acceptance gate), principle
MediationVerse. Owner: implementation, checked in review.

- Rule: a threshold on a scale-dependent quantity (a gradient, a multiplier slope, a residual) is a fraction of that
  quantity's own scale, with an absolute floor only to stop it reaching zero. A solver's status code (NLopt status -4, the
  roundoff-limited stop) is never accepted or rejected on its own: feasibility, stationarity and curvature decide.
- Evidence: #238, NEWS 0.12.0 (fixed `1e-12` slope floor rejected a correct fit: slope 2e-12 against a gradient of norm 1e4; now `1e-10`
  of the natural-unit gradient norm, never below `1e-12`); #276, NEWS 0.13.0 (every correct-basin start ended with status -4, leaving a
  wrong-branch optimum with a likelihood ratio about 2700 too high).
- Detection: exists: the floor fixture of the #213 gate on the reference BLAS (144 of 144 runs) and the restoration
  gate (`tests/sim/restoration-common.R`).
- Planted defect: restore the fixed `1e-12` slope floor; the extreme-scale floor fixture must fail on the reference BLAS.

**N-4. Accumulators and centering.** Scope: MediationVerse. Owner: method, then implementation.

- Rule: no reported number may depend on extended-precision accumulation. R's `sum()` and `mean()` accumulate in
  `long double` on platforms that have it and in `double` on a `noLD` build, so the last bits of any sum-like quantity may differ
  by platform. No universal bound is claimed: a tolerance on a sum-like quantity is derived from the problem's conditioning and
  a measured cross-platform error, as N-7 requires. Moments, and especially fourth moments, are
  formed from centered data, and the data are centered before fitting when the fit is invariant to location.
- Evidence: NEWS 0.23.0 (scaled statistics of `"MLM"`, `"MLMV"` and `"MLMVS"` change by a relative `1e-6` at a mean of `1e5`
  times the SD, `6e-5` at `1e6` and `2e-3` at `1e7`, because fourth moments come from raw data); centered coordinates for
  intercepts, GRILL G9 (`R/sem-ml.R`). **Not grounded:** the `noLD` platform dependence itself: no medfit finding, and CRAN's
  `noLD` flavor has not been run against medfit.
- Detection: exists in part: `test-sem-mean-scale.R` fits at mean/SD from 0 to 1e5 against an OLS oracle, and the MLM and MLMV
  QA files test invariance to a mean shift (`test-sem-mlm-qa.R`, `test-sem-mlmv-qa.R`); the shift sizes there, and whether
  any test pins the documented loss of accuracy at mean/SD 1e5 to 1e7 for the scaled statistics, were not checked. To add: a
  metamorphic test that adds `1e6 * sd` to every variable and requires the same estimates, SEs and statistics; a run on a
  `noLD` flavor through `rhub` (see N-8).
- Planted defect: form the fourth moments from raw data; the shifted-mean test must fail at `1e6`.

**N-5. Counts and overflow.** Scope: medfit only. Owner: implementation.

- Rule: a count formed as a product is checked against `.Machine$double.xmax` before each multiply, returned as an integer up
  to `.Machine$integer.max`, as a double above it and as `Inf` on overflow; a double count above 2^53 is labeled
  approximate wherever it is printed or stored; the decision to refuse is taken from the raw count before anything is
  allocated.
- Evidence: NEWS 0.14.1, the 64-branch cap (`.sem_raw_count()` and `.sem_raw_count_text()` in `R/sem-outcomes.R`).
- Detection: exists: `test-sem-branch-map.R` covers counts of 65 to 2^31, `2^40`, `2^60`, the 2^53 text boundary and an overflow
  to `Inf` (2,000 factors).
- Planted defect: replace the checked loop with `prod()` and an allocation of the grid; the over-2^53 case must fail by
  allocating, or by printing a count as exact.

**N-6. RNG streams and `ncores`.** Scope: MediationVerse. Owner: spec, then implementation.

- Rule: every random index or draw is generated in the calling process, in a fixed order, before work is spread over cores;
  workers receive indices and run deterministic code (`mc.set.seed = FALSE`). A fixed `seed` therefore gives the same
  `boot_estimates` for any `ncores` and for a sequential run. An internal use of the RNG that must not disturb the caller saves and restores `.Random.seed` and the RNG kind; the
  optimizer's start generation does (`R/sem-optim.R`), but the bootstrap routes seed the caller's stream with `set.seed(seed)`
  and do not restore it (`R/bootstrap.R`, `R/bootstrap-fiml.R`). That is a gap against this rule, left for the maintainer to
  rule on: either restore the state or document the seeding. A user `statistic_fn` that draws random numbers is outside the guarantee and the help page
  says so. BLAS thread effects in the last digits are also outside it.
- Evidence: #247, NEWS 0.11.1 (each worker drew from its own stream, so `ncores` changed the result; #251 is cited by the rforge memo and is not named in NEWS); `R/bootstrap.R`,
  `R/bootstrap-fiml.R` (the `rng_kind` and `.Random.seed` handling), `R/sem-optim.R`.
- Detection: exists: `test-bootstrap-reproducibility.R`, `test-bootstrap.R` and `test-bootstrap-fiml.R` run `ncores >= 2`.
  Checked 2026-12-15: `test-bootstrap-reproducibility.R` asserts `ncores = 1` against `ncores = 2` for the nonparametric and
  cluster paths (cluster: sequential against 2 only), and `test-bootstrap-fiml.R` checks that a seeded parametric FIML
  bootstrap is identical. It stays at `ncores <= 2` because `R CMD check --as-cran` refuses more cores. To add: an
  `ncores` 1, 2 and 4 equality assertion for each route, with the `ncores = 4` case local-only.
- Planted defect: draw the indices inside the worker; the `ncores` equality test must fail.
- Verified 2026-12-15 (R 4.6.2, one machine): `mc.set.seed = TRUE` with the `"L'Ecuyer-CMRG"` kind is **not** invariant to
  `ncores`. Eight seeded tasks gave different results for `ncores` 1, 2 and 4 with `mc.preschedule = TRUE`. With
  `mc.preschedule = FALSE`, 2 and 4 agreed but 1 differed, because `mc.cores = 1` runs sequentially without per-task streams.
  Each setting is reproducible on a repeat run. Indices drawn in the parent and passed to deterministic workers were
  identical for `ncores` 1 and 4. The rule above therefore stands, and a per-worker stream is not an acceptable substitute.

**N-7. Tolerance derivation.** Scope: MediationVerse. Owner: spec.

- Rule: follow TL-1 to TL-7 everywhere. A tolerance is derived from the measured error of the reference (a lavaan
  optimizer, a closed form, a hand calculation), written with its reason, set before the comparison is run, and never
  widened to absorb a disagreement; a disagreement beyond it is a finding that goes to the maintainer. It is valid only if
  the planted defect that moves the quantity it checks fails it. A relative tolerance is not used where the quantity can be
  near zero (a difference between nested log-likelihoods): use an absolute one. Tests state their tolerance explicitly.
- Evidence: TL-1 to TL-7; the `tol_est` and `tol_se` columns of `tests/sim/gates.csv`.
- Detection: exists for the two-level oracles; to add: a `gates.csv` column naming the source of each tolerance, and a review
  checklist line "which planted defect fails this tolerance?".
- Planted defect: widen a tolerance 10 times in a copy of the test; the matching planted defect must still fail the original
  and now pass the widened one, which shows the tolerance was binding.
- Verified 2026-12-15 (testthat 3.3.2, waldo 0.6.2): `testthat_tolerance()` is `sqrt(.Machine$double.eps)`, `1.49e-8`. That is looser
  than medfit's `1e-10` and `1e-12` pins, so tests pass `tolerance =` explicitly and never rely on the default.

**N-8. Platform and BLAS flavors.** Scope: MediationVerse. Owner: CI, with a release checklist line.

- Rule: a numerical gate passing on one BLAS says nothing about another. A release needs the gates green on the reference
  BLAS and on the OpenBLAS runner (`qc-monthly`). The repo does not agree on which BLAS the GitHub `ubuntu-latest` runner
  uses (`tests/sim/linux/Dockerfile` says OpenBLAS; `gates.yaml` and NEWS 0.11.1 say reference), so each gate run records its
  BLAS (`extSoftVersion()`, `La_library()`) and the reference build comes from the Dockerfile with `BLAS=reference`. The `noLD` flavor of CRAN's check farm, and MKL
  beyond the smoke subset, are known gaps: say so in the release checklist rather than imply coverage. A fixture or threshold added to a gate is run
  on both BLAS builds before it is merged to `main`.
- Evidence: #238 (verified on the reference BLAS only, then failed on the OpenBLAS runner); #276; the Linux `Dockerfile` and
  `run.sh` in `tests/sim/linux/`; `.github/workflows/qc-monthly.yaml`. **Not grounded:** `noLD`: no medfit finding and no run. MKL: no medfit
  finding, and one spot check (2026-12-03, run 47012223991, CRAN-mode smoke subset only: Status OK, 1813 passes, no failures).
- Detection: exists: the `gates` workflow and the monthly OpenBLAS record. To add: one `rhub` run on a `noLD` platform per release, and the full suite and gates on MKL
  (only the smoke subset has run), recorded in `planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md`.
- Planted defect: a threshold that passes only on the reference BLAS (for example a slope floor at the OpenBLAS roundoff
  level); the OpenBLAS runner must fail it.

**N-9. Frozen-fixture pins.** Scope: medfit only (the pin follows TL-6; other packages choose their own). Owner: CI.

- Rule: optimizer outputs frozen as fixtures are pinned at `1e-6`. CI Linux and macOS differ at about `1e-9`, so a tighter
  pin fails across platforms for no statistical reason. A fixture records the platform and BLAS it was generated on and the
  seed. Bit identity is checked locally only, never in CI.
- Evidence: TL-6.
- Detection: to add: a test that reads every frozen fixture's tolerance and refuses one below `1e-6`.
- Planted defect: pin a fixture at `1e-10`; the pin check must fail it. Shift a frozen value by `2e-6`; the fixture test must
  fail.

**N-10. Locale and collation.** Scope: MediationVerse. Owner: implementation, enforced in CI.

- Rule: library code does not depend on locale collation: it sorts with `sort(method = "radix")`. A test that changes the
  locale proves the change took effect (`collation_is_c()`) and skips otherwise. testthat pins collation to C inside tests,
  so rerunning the suite under other locales finds nothing.
- Evidence: #594, #595 (`Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` succeeded, `sort()` still returned C order, on three CRAN
  macOS flavors).
- Detection: exists: `tests/testthat/test-locale-guard.R` and `helper-locale.R`.
- Planted defect: exists in that file: a test source that changes the locale without referencing `collation_is_c()` must be
  reported.

**N-11. Cancellation.** Scope: medfit only (the cutoffs); the rule is MediationVerse. Owner: method.

- Rule: when a statistic is formed through cancellation (a ratio of traces, a difference of near-equal log-likelihoods), the
  expected relative error is derived (`eps` divided by the ratio) and written in the docs. Below a documented cutoff the
  function returns `NA` with a classed warning that names the check, never a number made of roundoff. The cutoff is tested
  at, above and below its value.
- Evidence: NEWS 0.23.0 (`medfit_warning_mlfamily_degenerate`: the cutoff is `tr(U Gamma)` at most `1e-10` of `tr(W Gamma)`;
  above it the relative error is about `1e-16` divided by the ratio; `"MLMV"` and `"MLMVS"` return `NA` up to about `1e-8`);
  `tests/testthat/test-sem-mlfamily-guards.R`.
- Detection: exists: the five degenerate-scaling checks, about 50 small fits, in the smoke subset.
- Planted defect: move the cutoff constant `.sem_mlfamily_zero_tol` from `1e-10` to `1e-14`; the classification test that
  expects `"trace_ratio"` at `0.5e-9` must fail. (That test checks the classification, not the size of the error a lower
  cutoff would let through.)

## Summary

| Id | Scope | Owner | Backed by a medfit finding | Detection |
|---|---|---|---|---|
| N-1 | MediationVerse | method | no: convention | exists |
| N-2 | principle MediationVerse, numbers medfit | method, spec | #213 | exists |
| N-3 | principle MediationVerse, gate medfit | implementation | #238, #276 | exists |
| N-4 | MediationVerse | method, implementation | partly: centering yes, `noLD` no | exists in part |
| N-5 | medfit | implementation | NEWS 64-branch cap | exists |
| N-6 | MediationVerse | spec, implementation | #247, #251 | exists, check each path |
| N-7 | MediationVerse | spec | TL-1 to TL-7 | exists for two-level, to add elsewhere |
| N-8 | MediationVerse | CI | partly: reference BLAS and OpenBLAS yes, MKL smoke subset only, `noLD` no | exists in part |
| N-9 | medfit | CI | TL-6 | to add |
| N-10 | MediationVerse | implementation, CI | #594, #595 | exists |
| N-11 | rule MediationVerse, cutoffs medfit | method | NEWS 0.23.0 | exists |

## Not grounded in an existing medfit finding

- **N-1** has no incident behind it. It records a practice the code already follows.
- **N-4**, the `noLD` platform dependence: no finding, and no `noLD` run.
- **N-8**, `noLD`: no finding, no run. MKL: no finding; only the smoke subset has run.
- **N-6** (L'Ecuyer streams) and **N-7** (the `testthat_tolerance()` default) were unverified in the first draft. Both were
  checked on 2026-12-15 (see their decisions). Neither rests on a medfit finding: they rest on that experiment, run on one
  machine.

## Consequences

- A method or spec that sets a threshold, a floor, a count, a seed policy or a fixture cites the N- id in a comment or in the
  spec where it decides, the way S4 and U3 tests cite TL ids.
- "To add" items are not done by this ADR. Each is a separate task under `planning/`, and the ones that change the objective,
  the solver path or a gate go through the risk-tier checklist.
- Nothing here changes R code, tests or CI. The `CLAUDE.md` pointer line is in place, and a thin review skill that cites
  these ids is a follow-up for the rforge side.
